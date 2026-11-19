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
/// Check literal defaults and require declared values for enumeration arguments.
fn check_argument_literal_default(
  type_ : @parser.Type,
  value : @parser.DefaultValue,
  typedefs : Map[StringView, TypeDef],
  definitions : Map[StringView, Definition],
) -> Unit raise {
  if value is Undefined {
    let (type_, nullable, _) = resolve_type_with_extended_attributes(
      type_,
      [],
      typedefs,
    )
    if !nullable &&
      type_ is SingleType(DistinguishableType(Identifier(identifier, _))) &&
      definitions.get(strip_underscore(identifier)) is Some(Enum(_)) {
      fail("The argument default must be one of the enumeration's values.")
    }
    return
  }
  let string_value = if value is String(token) {
    Some(token[1:token.length() - 1])
  } else {
    None
  }
  let pending = [type_]
  let visited = Set([])
  while pending.pop() is Some(type_) {
    if value is Null && is_nullable_type(type_) {
      return
    }
    match type_ {
      SingleType(Any) if value is (ConstValue(_) | Null | String(_)) => return
      UnionType(union_type, _) =>
        pending.push_iter(union_type.iter_member_types())
      SingleType(DistinguishableType(Identifier(identifier, _))) => {
        let name = strip_underscore(identifier)
        match (value, definitions.get(name)) {
          // Both the default and the enumeration entries retain their quotes.
          (String(token), Some(Enum(enum_))) if enum_.values.contains(token) =>
            return
          (Braces, Some(Dictionary(_))) => return
          _ => ()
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
      SingleType(DistinguishableType(Sequence(_, _))) if value is Brackets =>
        return
      _ => ()
    }
  }
  fail("Default literal does not match the argument type.")
}
