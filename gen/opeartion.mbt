///|
struct Operation {
  type_ : @parser.Type
  name : @parser.OperationName?
  argument_list : @parser.ArgumentList
  tag : OperationTag
}

///|
enum OperationTag {
  Regular
  Static
  Getter
  Setter
  Deleter
}

///|
fn Interface::operations_with_extended_attributes(
  self : Self,
) -> Array[(Operation, @parser.ExtendedAttributeList)] {
  let operations = []
  for member_ in self.members {
    if Operation::from_interface_member(member_) is Some(operation) {
      operations.push((operation, member_.extended_attribute_list))
    }
  }
  for partial in self.partials {
    for member_ in partial.members {
      if Operation::from_partial_interface_member(member_.body)
        is Some(operation) {
        operations.push((operation, member_.extended_attribute_list))
      }
    }
  }
  for mixin_ in self.mixins {
    for member_ in mixin_.members {
      if Operation::from_interface_mixin_member(member_.body) is Some(operation) {
        operations.push((operation, member_.extended_attribute_list))
      }
    }
    for partial in mixin_.partials {
      for member_ in partial.members {
        if Operation::from_interface_mixin_member(member_.body)
          is Some(operation) {
          operations.push((operation, member_.extended_attribute_list))
        }
      }
    }
  }
  operations
}

///|
fn Interface::operations(self : Self) -> Array[Operation] {
  self.operations_with_extended_attributes().map(operation => operation.0)
}

///|
/// If an operation has no identifier, then it must be declared to be a special operation using
/// one of the special keywords.
fn check_operation_has_identifier(operation : Operation) -> Unit raise {
  if operation.name is None {
    assert_true(operation.tag is (Getter | Setter | Deleter))
  }
}

///|
/// A nullable identifier used as an operation's return type must name a type definition.
fn check_operation_return_type_identifier(
  type_ : @parser.Type,
  definitions : Map[StringView, Definition],
) -> Unit raise {
  if type_ is SingleType(DistinguishableType(Identifier(identifier, Some))) {
    assert_true(
      definitions.get(strip_underscore(identifier))
      is Some(
        Interface(_)
        | Dictionary(_)
        | Enum(_)
        | Callback(_)
        | CallbackInterface(_)
        | Typedef(_),
      ),
    )
  }
}

///|
/// An operation argument type written as an identifier must name a type definition.
/// A dictionary identifier must appear without `?`.
fn check_operation_argument_type_identifiers(
  arguments : @parser.ArgumentList,
  definitions : Map[StringView, Definition],
) -> Unit raise {
  for argument in arguments.iter() {
    if argument_type(argument)
      is SingleType(DistinguishableType(Identifier(identifier, null))) {
      let valid = match definitions.get(strip_underscore(identifier)) {
        Some(
          Interface(_)
          | Enum(_)
          | Callback(_)
          | CallbackInterface(_)
          | Typedef(_),
        ) => true
        Some(Dictionary(_)) => null is None
        _ => false
      }
      assert_true(valid)
    }
  }
}

///|
fn check_operation_argument_names_unique(
  arguments : @parser.ArgumentList,
) -> Unit raise {
  let names = Set([])
  for argument in arguments.iter() {
    let name = name_of_argument(argument)
    if !names.add_and_check(name) {
      fail("Duplicate operation argument name '\{name}'.")
    }
  }
}

///|
fn check_operation_variadic_argument_position(
  arguments : @parser.ArgumentList,
) -> Unit raise {
  let mut seen_variadic_argument = false
  for argument in arguments.iter() {
    if seen_variadic_argument {
      fail("A variadic argument must be the final argument of an operation.")
    }
    seen_variadic_argument = argument.argument_rest is Ellipsisable(_, Some, _)
  }
}

///|
fn check_operation_names_on_namespace(namespace_ : Namespace) -> Unit raise {
  let members = namespace_.members
    .iter()
    .map(member_ => member_.body)
    .concat(
      namespace_.partials
      .iter()
      .flat_map(partial => partial.members.iter().map(member_ => member_.body)),
    )
  let operation_names = []
  let non_operation_names = Set([])
  for member_ in members {
    if member_ is Const(constant) {
      non_operation_names.add(strip_underscore(constant.identifier))
    } else if Attribute::from_namespace_member(member_) is Some(attribute) {
      non_operation_names.add(name_of_attribute(attribute))
    } else if Operation::from_namespace_member(member_) is Some(operation) &&
      name_of_operation(operation) is Some(name) {
      operation_names.push(name)
    }
  }
  for name in operation_names {
    if non_operation_names.contains(name) {
      let namespace_name = strip_underscore(namespace_.identifier)
      fail(
        "Operation '\{name}' conflicts with a constant or attribute in namespace '\{namespace_name}'.",
      )
    }
  }
}

///|
fn Operation::is_named_getter(
  self : Self,
  typedefs : Map[StringView, TypeDef],
) -> Bool {
  guard self.tag is Getter else { return false }
  guard self.argument_list
    is Some({ argument_rest: Ellipsisable(type_, None, _), .. }, None) else {
    return false
  }
  let (type_, nullable, _) = resolve_type_with_extended_attributes(
    type_,
    [],
    typedefs,
  )
  !nullable &&
  type_ is SingleType(DistinguishableType(StringType(DOMString, _)))
}

///|
fn Operation::from_interface_member(
  interface_member : InterfaceMember,
) -> Operation? {
  match interface_member.body {
    PartialInterfaceMember(x) => Operation::from_partial_interface_member(x)
    _ => None
  }
}

///|
fn Operation::from_partial_interface_member(
  partial_interface_member : @parser.PartialInterfaceMember,
) -> Operation? {
  match partial_interface_member {
    Operation(
      RegularOperation(
        { type_, operation_rest: { optional_operation_name, argument_list, }, }
      )
    ) =>
      Some(Operation::{
        type_,
        name: match optional_operation_name {
          Some(name) => Some(name)
          None => None
        },
        argument_list,
        tag: Regular,
      })
    Operation(
      SpecialOperation(
        {
          regular_operation: {
            type_,
            operation_rest: { optional_operation_name, argument_list, },
          },
          special,
        }
      )
    ) =>
      Some(Operation::{
        type_,
        name: match optional_operation_name {
          Some(name) => Some(name)
          None => None
        },
        argument_list,
        tag: match special {
          Getter => Getter
          Setter => Setter
          Deleter => Deleter
        },
      })
    StaticMember(
      {
        static_member_rest: RegularOperation(
          {
            type_,
            operation_rest: { optional_operation_name, argument_list, },
          }
        ),
      }
    ) =>
      Some(Operation::{
        type_,
        name: match optional_operation_name {
          Some(name) => Some(name)
          None => None
        },
        argument_list,
        tag: Static,
      })
    _ => None
  }
}

///|
fn Operation::from_interface_mixin_member(
  interface_mixin_member : @parser.MixinMember,
) -> Operation? {
  match interface_mixin_member {
    RegularOperation(
      { type_, operation_rest: { optional_operation_name, argument_list, }, }
    ) =>
      Some(Operation::{
        type_,
        name: match optional_operation_name {
          Some(name) => Some(name)
          None => None
        },
        argument_list,
        tag: Regular,
      })
    _ => None
  }
}

///|
fn Operation::from_namespace_member(
  namespace_member : @parser.NamespaceMember,
) -> Operation? {
  match namespace_member {
    RegularOperation(
      { type_, operation_rest: { optional_operation_name, argument_list, }, }
    ) =>
      Some(Operation::{
        type_,
        name: match optional_operation_name {
          Some(name) => Some(name)
          None => None
        },
        argument_list,
        tag: Regular,
      })
    _ => None
  }
}

///|
fn Operation::from_callback_interface_member(
  callback_interface_member : @parser.CallbackInterfaceMember,
) -> Operation? {
  match callback_interface_member {
    RegularOperation(
      { type_, operation_rest: { optional_operation_name, argument_list, }, }
    ) =>
      Some(Operation::{
        type_,
        name: match optional_operation_name {
          Some(name) => Some(name)
          None => None
        },
        argument_list,
        tag: Regular,
      })
    _ => None
  }
}
