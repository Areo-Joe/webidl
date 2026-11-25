///|
priv enum JsonTypeVisit {
  Type(@parser.Type)
  Named(StringView)
  FinishNamed(StringView)
}

///|
fn interface_has_to_json(interface : Interface) -> Bool raise {
  let visited = Set([])
  let mut current = Some(interface)
  while current is Some(interface) &&
        visited.add_and_check(name_of_interface(interface)) {
    if interface
      .operations()
      .iter()
      .any(operation => {
        operation.tag is Regular &&
        name_of_operation(operation) == Some("toJSON"[:])
      }) {
      return true
    }
    current = interface.inheritance
  }
  false
}

///|
/// Classify a return type using the Web IDL definition of JSON types.
fn is_json_type(
  type_ : @parser.Type,
  definitions : Map[StringView, Definition],
) -> Bool raise {
  let pending = [JsonTypeVisit::Type(type_)]
  let visiting : Set[StringView] = Set([])
  let visited : Set[StringView] = Set([])
  while pending.pop() is Some(visit) {
    match visit {
      Type(UnionType(union_type, _)) =>
        pending.push_iter(
          union_type.iter_member_types().map(type_ => Type(type_)),
        )
      Type(
        SingleType(
          DistinguishableType(
            PrimitiveType(
              UnsignedIntegerType(_)
              | UnrestrictedFloatType(_)
              | Boolean
              | Byte
              | Octet,
              _,
            )
            | StringType(_, _)
            | Object(_),
          ),
        ),
      ) => ()
      Type(
        SingleType(
          DistinguishableType(Sequence(inner, _) | FrozenArray(inner, _)),
        ),
      ) => pending.push(Type(inner.type_))
      Type(SingleType(DistinguishableType(RecordType(record, _)))) =>
        pending.push(Type(record.type_with_extended_attributes.type_))
      Type(SingleType(DistinguishableType(Identifier(name, _)))) =>
        pending.push(Named(strip_underscore(name)))
      Type(_) => return false
      Named(name) => {
        if visited.contains(name) {
          continue
        }
        // A recursive alias or dictionary has no finite expansion.
        guard visiting.add_and_check(name) else { return false }
        pending.push(FinishNamed(name))
        match definitions.get(name) {
          Some(Enum(_)) => ()
          Some(Interface(interface)) =>
            if !interface_has_to_json(interface) {
              return false
            }
          Some(Typedef(typedef_)) =>
            pending.push(Type(typedef_.type_with_extended_attributes.type_))
          Some(Dictionary(dictionary)) => {
            for member_ in dictionary.members {
              pending.push(Type(dictionary_member_type(member_.body)))
            }
            for partial in dictionary.partials {
              for member_ in partial.members {
                pending.push(Type(dictionary_member_type(member_.body)))
              }
            }
            if dictionary.inheritance is Some(parent) {
              let name = strip_underscore(parent)
              guard definitions.get(name) is Some(Dictionary(_)) else {
                return false
              }
              pending.push(Named(name))
            }
          }
          _ => return false
        }
      }
      FinishNamed(name) => {
        visiting.remove(name)
        visited.add(name)
      }
    }
  }
  true
}

///|
/// A toJSON operation must take zero arguments and return a JSON type.
fn check_to_json_operation(
  operation : Operation,
  definitions : Map[StringView, Definition],
) -> Unit raise {
  guard name_of_operation(operation) == Some("toJSON"[:]) else { return }
  assert_true(operation.argument_list is None)
  assert_true(is_json_type(operation.type_, definitions))
}
