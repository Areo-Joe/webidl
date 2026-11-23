///|
fn is_valid_default(attr : @parser.ExtendedAttribute) -> Bool {
  match attr {
    NoArgs(attr) => attr.identifier == "Default"
    _ => false
  }
}

///|
/// The [Default] extended attribute must not be used on anything other than a
/// regular operation that has default method steps defined.
fn check_default_on_operation(
  operation : Operation,
  typedefs : Map[StringView, TypeDef],
) -> Unit raise {
  assert_false(operation.tag is Static)
  assert_eq(name_of_operation(operation), Some("toJSON"[:]))
  let (type_, nullable, _) = resolve_type_with_extended_attributes(
    operation.type_,
    [],
    typedefs,
  )
  assert_true(!nullable && type_ is SingleType(DistinguishableType(Object(_))))
}
