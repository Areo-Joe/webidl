///|
fn dictionary_member_type(
  member_ : @parser.DictionaryMemberRest,
) -> @parser.Type {
  match member_ {
    Required(type_with_extended_attributes, _) =>
      type_with_extended_attributes.type_
    Optional(type_, _, _) => type_
  }
}

///|
/// The type of the attribute, after resolving typedefs, must not be a nullable or
/// non-nullable version of any of the following types:
/// - a sequence type
/// - an async sequence type
/// - a dictionary type
/// - a record type
/// - a union type that has a nullable or non-nullable sequence type, dictionary,
///   or record as one of its flattened member types
fn check_attribute_type_no_dictionary(
  type_ : @parser.Type,
  typedefs : Map[StringView, TypeDef],
  dictionary_names : Set[StringView],
) -> Unit raise {
  let pending = [type_]
  let visited : Set[StringView] = Set([])
  while pending.pop() is Some(type_) {
    match type_ {
      UnionType(union_type, _) =>
        pending.push_iter(union_type.iter_member_types())
      SingleType(DistinguishableType(Identifier(identifier, _))) => {
        let name = strip_underscore(identifier)
        assert_false(dictionary_names.contains(name))
        if !visited.contains(name) && typedefs.get(name) is Some(typedef_) {
          visited.add(name)
          pending.push(typedef_.type_with_extended_attributes.type_)
        }
      }
      _ => ()
    }
  }
}

///|
fn dictionary_has_required_members(
  dictionary : Dictionary,
  definitions : Map[StringView, Definition],
) -> Bool {
  let mut current = dictionary
  let visited = Set([])
  while visited.add_and_check(strip_underscore(current.identifier)) {
    if current.members.iter().any(member_ => member_.body is Required(_, _)) ||
      current.partials
      .iter()
      .any(partial => {
        partial.members.iter().any(member_ => member_.body is Required(_, _))
      }) {
      return true
    }
    guard current.inheritance is Some(parent_name) &&
      definitions.get(strip_underscore(parent_name)) is Some(Dictionary(parent)) else {
      break
    }
    current = parent
  }
  false
}

///|
/// Whether a trailing argument of this type requires a default value.
fn dictionary_argument_requires_default(
  type_ : @parser.Type,
  typedefs : Map[StringView, TypeDef],
  definitions : Map[StringView, Definition],
) -> Bool {
  let (type_, _, _) = resolve_type_with_extended_attributes(type_, [], typedefs)
  let types = if type_ is UnionType(union_type, _) {
    flattened_member_types(union_type, typedefs).iter()
  } else {
    Iter::singleton(type_)
  }
  types.any(type_ => {
    type_ is SingleType(DistinguishableType(Identifier(identifier, _))) &&
    definitions.get(strip_underscore(identifier))
    is Some(Dictionary(dictionary)) &&
    !dictionary_has_required_members(dictionary, definitions)
  })
}
