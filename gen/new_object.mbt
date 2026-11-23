///|
fn is_valid_new_object(attr : @parser.ExtendedAttribute) -> Bool {
  match attr {
    NoArgs(attr) => attr.identifier == "NewObject"
    _ => false
  }
}

///|
/// [NewObject] requires a regular or static operation whose return type is an
/// interface type or a promise type.
fn check_new_object_on_operation(
  operation : Operation,
  typedefs : Map[StringView, TypeDef],
  definitions : Map[StringView, Definition],
) -> Unit raise {
  // A named special operation also declares a regular operation.
  assert_true(operation.tag is Static || operation.name is Some(_))
  let (type_, nullable, _) = resolve_type_with_extended_attributes(
    operation.type_,
    [],
    typedefs,
  )
  let valid_return_type = match type_ {
    SingleType(PromiseType(_)) => true
    SingleType(DistinguishableType(Identifier(identifier, _))) =>
      definitions.get(strip_underscore(identifier)) is Some(Interface(_))
    _ => false
  }
  assert_true(!nullable && valid_return_type)
}
