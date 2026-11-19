///|
fn check_primitive_argument_literal_default(
  type_ : @parser.PrimitiveType,
  value : @parser.ConstValue,
) -> Unit raise {
  // Floating-point defaults can also be written using integer tokens.
  match (type_, value) {
    (UnrestrictedFloatType(FloatType(float_type)), Integer(_)) => {
      let (_, radix, digits) = integer_constant_parts(value)
      let magnitude = @string.parse_bigint(digits, radix~)
      // Use the largest finite IEEE 754 value before any floating-point rounding.
      let maximum = match float_type {
        Float => (1N << 128) - (1N << 104)
        Double => (1N << 1024) - (1N << 971)
      }
      assert_true(magnitude <= maximum)
    }
    (UnrestrictedFloatType(UnrestrictedFloatType(_)), Integer(_)) => ()
    _ => check_constant_value(type_, value)
  }
}

///|
/// Check boolean, numeric, null, and string argument defaults.
fn check_argument_literal_default(
  type_ : @parser.Type,
  value : @parser.DefaultValue,
  typedefs : Map[StringView, TypeDef],
  definitions : Map[StringView, Definition],
) -> Unit raise {
  guard value is (ConstValue(_) | Null | String(_)) else { return }
  let string_value = if value is String(token) {
    Some(token[1:token.length() - 1])
  } else {
    None
  }
  let pending = [type_]
  let visited = Set([])
  while pending.pop() is Some(type_) {
    if type_ is SingleType(Any) || (value is Null && is_nullable_type(type_)) {
      return
    }
    match type_ {
      UnionType(union_type, _) =>
        pending.push_iter(union_type.iter_member_types())
      SingleType(DistinguishableType(Identifier(identifier, _))) => {
        let name = strip_underscore(identifier)
        if string_value is Some(_) && definitions.get(name) is Some(Enum(_)) {
          return
        }
        if typedefs.get(name) is Some(typedef_) && visited.add_and_check(name) {
          pending.push(typedef_.type_with_extended_attributes.type_)
        }
      }
      SingleType(DistinguishableType(PrimitiveType(primitive, _))) if value
        is ConstValue(literal) =>
        try check_primitive_argument_literal_default(primitive, literal) catch {
          _ => ()
        } noraise {
          _ => return
        }
      SingleType(DistinguishableType(StringType(string_type, _))) if string_value
        is Some(text) =>
        match string_type {
          DOMString | USVString => return
          ByteString => if text.iter().all(ch => ch.to_int() <= 0xFF) { return }
        }
      _ => ()
    }
  }
  fail("Default literal does not match the argument type.")
}
