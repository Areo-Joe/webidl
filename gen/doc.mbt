///|
fn doc(definitions : @parser.Definitions) -> Unit raise {
  // The identifier of any of the abovementioned IDL constructs (except operation arguments) must not be "constructor", "toString", or begin with a U+005F (_). These are known as reserved identifiers.
  // Although the "toJSON" identifier is not a reserved identifier, it must only be used for regular operations that convert objects to JSON types, as described in § 2.5.3.1 toJSON.

  let definitions = Definition::from_parser(definitions)

  let definition_names = definitions.filter_map(name_of_definition)

  // Within the set of IDL fragments that a given implementation supports, the identifier of every interface, namespace, dictionary, enumeration, callback function, callback interface and typedef must not be the same as the identifier of any other interface, namespace, dictionary, enumeration, callback function, callback interface or typedef.
  let no_name_conflict_definitions = definitions.filter_map(x => {
    match x {
      Interface(_)
      | Callback(_)
      | Namespace(_)
      | Dictionary(_)
      | Enum(_)
      | CallbackInterface(_)
      | Typedef(_) => Some(x)
      _ => None
    }
  })

  let no_conflict_names = no_name_conflict_definitions.filter_map(
    name_of_definition,
  )

  assert_eq(no_conflict_names.length(), Set(no_conflict_names).length())

  let typedefs = definitions.filter_map(x => {
    match x {
      Typedef(typedef_) => Some(typedef_)
      _ => None
    }
  })
  check_typedef_type_not_typedef(typedefs)

  let typedef_index = Map([])
  for typedef_ in typedefs {
    typedef_index.set(strip_underscore(typedef_.identifier), typedef_)
  }

  let dictionary_names = Set(
    definitions.filter_map(definition => {
      match definition {
        Dictionary(dictionary) => Some(strip_underscore(dictionary.identifier))
        _ => None
      }
    }),
  )

  let definition_index = Map([])
  for definition in no_name_conflict_definitions {
    if name_of_definition(definition) is Some(name) {
      definition_index.set(name, definition)
    }
  }
  for definition in definitions {
    if definition is InterfaceMixin(mixin_) {
      let name = name_of_interface_mixin(mixin_)
      match definition_index.get(name) {
        Some(
          Interface(_)
          | Dictionary(_)
          | Enum(_)
          | Callback(_)
          | CallbackInterface(_)
          | Typedef(_)
        ) => ()
        _ => definition_index.set(name, definition)
      }
    }
  }

  let attributes = definitions
    .map(definition => {
      match definition {
        Interface(interface) =>
          interface.members
          .iter()
          .filter_map(x => {
            Attribute::from_interface_member(x.body).map(attribute => {
              (attribute, x.extended_attribute_list)
            })
          })
          .collect()
        InterfaceMixin(interface_mixin) =>
          interface_mixin.members
          .iter()
          .filter_map(x => {
            Attribute::from_mixin_member(x.body).map(attribute => {
              (attribute, x.extended_attribute_list)
            })
          })
          .collect()
        PartialInterface(interface) =>
          interface.members
          .iter()
          .filter_map(x => {
            Attribute::from_partial_interface_member(x.body).map(attribute => {
              (attribute, x.extended_attribute_list)
            })
          })
          .collect()
        PartialInterfaceMixin(partial_interface_mixin) =>
          partial_interface_mixin.members
          .iter()
          .filter_map(x => {
            Attribute::from_mixin_member(x.body).map(attribute => {
              (attribute, x.extended_attribute_list)
            })
          })
          .collect()
        Namespace(x) =>
          x.members
          .iter()
          .filter_map(x => {
            Attribute::from_namespace_member(x.body).map(attribute => {
              (attribute, x.extended_attribute_list)
            })
          })
          .collect()
        PartialNamespace(x) =>
          x.members
          .iter()
          .filter_map(x => {
            Attribute::from_namespace_member(x.body).map(attribute => {
              (attribute, x.extended_attribute_list)
            })
          })
          .collect()
        _ => []
      }
    })
    .flatten()

  let attribute_names = attributes.map(attribute => {
    name_of_attribute(attribute.0)
  })

  for (attribute, member_attributes) in attributes {
    if member_attributes.iter().any(is_valid_same_object) {
      check_same_object_on_attribute(attribute, typedef_index, definition_index)
    }
    if member_attributes.iter().any(is_valid_legacy_lenient_setter) {
      check_legacy_lenient_setter_on_attribute(attribute, member_attributes)
    }
    if member_attributes.iter().any(is_valid_legacy_lenient_this) {
      check_legacy_lenient_this_on_attribute(attribute)
    }
    if member_attributes
      .iter()
      .any(attr => is_valid_put_forwards(attr) is Some(_)) {
      check_put_forwards_placement(attribute, member_attributes)
    }
    if member_attributes.iter().any(is_valid_replaceable) {
      check_replaceable_on_attribute(attribute, member_attributes)
    }
    if member_attributes.iter().any(is_valid_legacy_unforgeable) {
      check_legacy_unforgeable_on_attribute(attribute)
    }
    check_promise_attribute(attribute, member_attributes, typedef_index)
    check_attribute_type_identifier(
      attribute.type_with_extended_attributes.type_,
      definition_index,
    )
    check_type(
      attribute.type_with_extended_attributes.type_,
      typedef_index,
      dictionary_names,
      definition_index,
      allow_frozen_array=!(attribute.tag is NamespaceReadOnly),
      allow_observable_array=!(attribute.tag
        is (NamespaceReadOnly | StaticReadOnly | StaticReadWrite)),
      extended_attributes=attribute.type_with_extended_attributes.extended_attribute_list
        .iter()
        .collect(),
    )
    check_attribute_type_no_sequence(
      attribute.type_with_extended_attributes.type_,
      typedef_index,
    )
    check_attribute_type_no_async_sequence(
      attribute.type_with_extended_attributes.type_,
      typedef_index,
    )
    check_attribute_type_no_dictionary(
      attribute.type_with_extended_attributes.type_,
      typedef_index,
      dictionary_names,
    )
    check_attribute_type_no_record(
      attribute.type_with_extended_attributes.type_,
      typedef_index,
    )
  }

  let dictionary_members = definitions
    .filter_map(x => {
      match x {
        Dictionary(x) =>
          Some(x.members.map(x => (x.body, x.extended_attribute_list)))
        PartialDictionary(x) =>
          Some(x.members.map(x => (x.body, x.extended_attribute_list)))
        _ => None
      }
    })
    .flatten()

  let dictionary_member_names = dictionary_members.map(member_ => {
    name_of_dictionary_member(member_.0)
  })

  for (dictionary_member, member_attributes) in dictionary_members {
    let type_ = match dictionary_member {
      Required(type_with_extended_attributes, _) =>
        type_with_extended_attributes.type_
      Optional(type_, _, _) => type_
    }
    let extended_attributes = dictionary_member_type_extended_attributes(
      dictionary_member, member_attributes,
    )
    check_type(
      type_,
      typedef_index,
      dictionary_names,
      definition_index,
      extended_attributes~,
    )
    check_type_not_nullable_dictionary(type_, typedef_index, dictionary_names)
    check_type_not_undefined(type_, typedef_index)
  }

  let constants = definitions
    .filter_map(x => {
      match x {
        Interface(interface) =>
          Some(
            interface.members
            .iter()
            .filter_map(x => {
              match x.body {
                PartialInterfaceMember(Const(c)) => Some(c)
                _ => None
              }
            }),
          )
        PartialInterface(partial_interface) =>
          Some(
            partial_interface.members
            .iter()
            .filter_map(x => {
              match x.body {
                Const(c) => Some(c)
                _ => None
              }
            }),
          )
        InterfaceMixin(interface_mixin) =>
          Some(
            interface_mixin.members
            .iter()
            .filter_map(x => {
              match x.body {
                Const(c) => Some(c)
                _ => None
              }
            }),
          )
        PartialInterfaceMixin(partial_interface_mixin) =>
          Some(
            partial_interface_mixin.members
            .iter()
            .filter_map(x => {
              match x.body {
                Const(c) => Some(c)
                _ => None
              }
            }),
          )
        Namespace(namespace_) =>
          Some(
            namespace_.members
            .iter()
            .filter_map(x => {
              match x.body {
                Const(c) => Some(c)
                _ => None
              }
            }),
          )
        PartialNamespace(partial_namespace) =>
          Some(
            partial_namespace.members
            .iter()
            .filter_map(x => {
              match x.body {
                Const(c) => Some(c)
                _ => None
              }
            }),
          )
        CallbackInterface(callback_interface) =>
          Some(
            callback_interface.members
            .iter()
            .filter_map(x => {
              match x.1 {
                Const(c) => Some(c)
                _ => None
              }
            }),
          )
        _ => None
      }
    })
    .map(x => x.collect())
    .flatten()

  let constant_names = constants.map(x => strip_underscore(x.identifier))

  let operations = definitions
    .map(definition => {
      match definition {
        Interface(interface) =>
          interface.members
          .iter()
          .filter_map(x => {
            Operation::from_interface_member(x).map(operation => {
              (operation, x.extended_attribute_list)
            })
          })
          .collect()
        PartialInterface(partial_interface) =>
          partial_interface.members
          .iter()
          .filter_map(x => {
            Operation::from_partial_interface_member(x.body).map(operation => {
              (operation, x.extended_attribute_list)
            })
          })
          .collect()
        InterfaceMixin(interface_mixin) =>
          interface_mixin.members
          .iter()
          .filter_map(x => {
            Operation::from_interface_mixin_member(x.body).map(operation => {
              (operation, x.extended_attribute_list)
            })
          })
          .collect()
        PartialInterfaceMixin(partial_interface_mixin) =>
          partial_interface_mixin.members
          .iter()
          .filter_map(x => {
            Operation::from_interface_mixin_member(x.body).map(operation => {
              (operation, x.extended_attribute_list)
            })
          })
          .collect()
        Namespace(namespace_) =>
          namespace_.members
          .iter()
          .filter_map(x => {
            Operation::from_namespace_member(x.body).map(operation => {
              (operation, x.extended_attribute_list)
            })
          })
          .collect()
        PartialNamespace(namespace_) =>
          namespace_.members
          .iter()
          .filter_map(x => {
            Operation::from_namespace_member(x.body).map(operation => {
              (operation, x.extended_attribute_list)
            })
          })
          .collect()
        CallbackInterface(callback_interface) =>
          callback_interface.members
          .iter()
          .filter_map(x => {
            Operation::from_callback_interface_member(x.1).map(operation => {
              (operation, x.0)
            })
          })
          .collect()
        _ => []
      }
    })
    .flatten()

  let operation_names = operations.filter_map(pair => name_of_operation(pair.0))

  for (operation, member_attributes) in operations {
    if member_attributes.iter().any(is_valid_default) {
      check_default_on_operation(operation, typedef_index)
    }
    if member_attributes.iter().any(is_valid_new_object) {
      check_new_object_on_operation(operation, typedef_index, definition_index)
    }
    check_operation_return_type_identifier(operation.type_, definition_index)
    check_type(
      operation.type_,
      typedef_index,
      dictionary_names,
      definition_index,
    )
    check_operation_argument_type_identifiers(
      operation.argument_list,
      definition_index,
    )
    check_arguments(
      operation.argument_list,
      typedef_index,
      dictionary_names,
      definition_index,
    )
    check_operation_argument_names_unique(operation.argument_list)
    check_operation_variadic_argument_position(operation.argument_list)
  }

  let callbacks = definitions.filter_map(definition => {
    match definition {
      Callback(callback) => Some(callback)
      _ => None
    }
  })
  for callback in callbacks {
    check_type(
      callback.type_,
      typedef_index,
      dictionary_names,
      definition_index,
    )
    check_arguments(
      callback.argument_list,
      typedef_index,
      dictionary_names,
      definition_index,
    )
  }

  for definition in definitions {
    match definition {
      Interface(interface) => {
        check_legacy_factory_function_overloads(
          interface, typedef_index, definition_index,
        )
        for attr in interface.extended_attribute_list.iter() {
          if is_valid_legacy_factory_function(attr) is Some(factory) {
            check_arguments(
              factory.argument_list,
              typedef_index,
              dictionary_names,
              definition_index,
            )
          }
        }
        for interface_member in interface.members {
          match interface_member.body {
            Constructor(constructor_) =>
              check_arguments(
                constructor_.argument_list,
                typedef_index,
                dictionary_names,
                definition_index,
              )
            PartialInterfaceMember(body) =>
              check_collection_types(
                body, typedef_index, dictionary_names, definition_index,
              )
          }
        }
      }
      PartialInterface(partial) =>
        for interface_member in partial.members {
          check_collection_types(
            interface_member.body,
            typedef_index,
            dictionary_names,
            definition_index,
          )
        }
      _ => ()
    }
  }

  let operations_not_regular = operations.filter_map(pair => {
    let (operation, _) = pair
    match operation.tag {
      Regular => None
      _ => Some(operation)
    }
  })

  let operation_names_not_regular = operations_not_regular.filter_map(
    name_of_operation,
  )

  // The identifier of any of the abovementioned IDL constructs (except operation arguments) must not be "constructor", "toString", or begin with a U+005F (_). These are known as reserved identifiers.
  assert_true(
    (definition_names +
    attribute_names +
    dictionary_member_names +
    constant_names +
    operation_names).every(name => {
      name != "constructor" && name != "toString" && !name.has_prefix("_")
    }),
  )

  // Although the "toJSON" identifier is not a reserved identifier, it must only be used for regular operations that convert objects to JSON types, as described in § 2.5.3.1 toJSON.
  assert_true(
    (definition_names +
    attribute_names +
    dictionary_member_names +
    constant_names +
    operation_names_not_regular).every(name => name != "toJSON"),
  )

  for typedef_ in typedefs {
    check_type(
      typedef_.type_with_extended_attributes.type_,
      typedef_index,
      dictionary_names,
      definition_index,
      allow_frozen_array=true,
      allow_observable_array=true,
      extended_attributes=typedef_.type_with_extended_attributes.extended_attribute_list
        .iter()
        .collect(),
    )
  }
  for constant in constants {
    check_constant_name(constant)
    let primitive_type = primitive_type_of_constant(
      constant.const_type,
      typedefs,
    )
    check_constant_value(primitive_type, constant.const_value)
  }

  let interfaces = definitions.filter_map(x => {
    match x {
      Interface(interface) => Some(interface)
      _ => None
    }
  })
  let interface_mixins = definitions.filter_map(x => {
    match x {
      InterfaceMixin(i) => Some(i)
      _ => None
    }
  })
  let partial_interfaces = definitions.filter_map(x => {
    match x {
      PartialInterface(i) => Some(i)
      _ => None
    }
  })
  let callback_interfaces = definitions.filter_map(x => {
    match x {
      CallbackInterface(i) => Some(i)
      _ => None
    }
  })
  check_interfaces(interfaces, partial_interfaces, typedef_index)
  check_interface_mixins(interface_mixins, interfaces)
  check_callback_interfaces(callback_interfaces, interfaces)
  for (operation, _) in operations {
    check_operation_has_identifier(operation)
  }
  let available_global_names = interfaces
    .map(interface => global_names(interface.extended_attribute_list))
    .flatten()
  for definition in definitions {
    if definition is Namespace(namespace_) {
      check_exposed_on_namespace(namespace_)
      check_operation_names_on_namespace(namespace_)
      check_exposed_global_names_on_namespace(
        namespace_, available_global_names,
      )
      check_exposed_overloads_on_namespace(namespace_)
      let namespace_exposure_set = exposure_set(
        ExposedSetStruct::Namespace(namespace_),
        None,
      )
      for partial in namespace_.partials {
        if ExposedAble::PartialNamespace(partial).exposed_attribute()
          is Some(exposed) {
          check_exposed_partial_namespace_member_no_duplicate(partial)
          check_exposed_partial_is_subset_of_original(
            exposed, namespace_exposure_set,
          )
        }
      }
      check_exposed_namespace_member_is_subset_of_namespace(
        namespace_, namespace_exposure_set,
      )
      check_is_valid_cross_origin_isolated_on_namespace(namespace_)
      check_cross_origin_isolated_overloads_on_namespace(namespace_)
      check_is_valid_secure_context_on_namespace(namespace_)
      check_secure_context_namespace_no_cross_origin_isolated(namespace_)
      check_secure_context_overloads_on_namespace(namespace_)
    }
  }
  for interface in interfaces {
    check_put_forwards_on_interface(interface, typedef_index, definition_index)
    check_legacy_unforgeable_on_interface(interface)
  }
}
