///|
fn is_valid_cross_origin_isolated(attr : @parser.ExtendedAttribute) -> Bool {
  match attr {
    NoArgs(attr) => attr.identifier == "CrossOriginIsolated"
    _ => false
  }
}

///|
/// If [CrossOriginIsolated] appears on an overloaded operation, then it must appear on all overloads.
fn check_cross_origin_isolated_overloads_on_interface(
  interface : Interface,
) -> Unit raise {
  check_overload_extended_attribute_on_interface(interface, attributes => {
    attributes.iter().any(is_valid_cross_origin_isolated)
  })
}

///|
/// If [CrossOriginIsolated] appears on an overloaded operation, then it must appear on all overloads.
fn check_cross_origin_isolated_overloads_on_interface_mixin(
  mixin_ : InterfaceMixin,
) -> Unit raise {
  check_overload_extended_attribute_on_interface_mixin(mixin_, attributes => {
    attributes.iter().any(is_valid_cross_origin_isolated)
  })
}

///|
/// If [CrossOriginIsolated] appears on an overloaded operation, then it must appear on all overloads.
/// The JavaScript binding applies the effective overload set algorithm to
/// namespace operations in § 3.7.7. Apply the consistency rule to those
/// overloads as well. The definition of overloading in § 2.5.8 names only interfaces.
fn check_cross_origin_isolated_overloads_on_namespace(
  namespace_ : Namespace,
) -> Unit raise {
  check_overload_extended_attribute_on_namespace(namespace_, attributes => {
    attributes.iter().any(is_valid_cross_origin_isolated)
  })
}

///|
/// The [CrossOriginIsolated] extended attribute must not be specified both on
/// an interface member and its interface or partial interface;
fn check_is_valid_cross_origin_isolated_on_interface(
  interface : Interface,
  interface_marked~ : Bool,
) -> Unit raise {
  if interface_marked {
    for interface_member in interface.members {
      assert_false(
        interface_member.extended_attribute_list
        .iter()
        .any(is_valid_cross_origin_isolated),
      )
    }
  }

  for partial in interface.partials {
    if interface_marked ||
      partial.extended_attribute_list.iter().any(is_valid_cross_origin_isolated) {
      for partial_interface_member in partial.members {
        assert_false(
          partial_interface_member.extended_attribute_list
          .iter()
          .any(is_valid_cross_origin_isolated),
        )
      }
    }
  }
}

///|
/// The [CrossOriginIsolated] extended attribute must not be specified both on
/// an interface mixin member and its interface mixin or partial interface mixin;
fn check_is_valid_cross_origin_isolated_on_interface_mixin(
  mixin_ : InterfaceMixin,
  mixin_marked~ : Bool,
) -> Unit raise {
  if mixin_marked {
    for member_ in mixin_.members {
      assert_false(
        member_.extended_attribute_list
        .iter()
        .any(is_valid_cross_origin_isolated),
      )
    }
  }
  for partial in mixin_.partials {
    if mixin_marked ||
      partial.extended_attribute_list.iter().any(is_valid_cross_origin_isolated) {
      for member_ in partial.members {
        assert_false(
          member_.extended_attribute_list
          .iter()
          .any(is_valid_cross_origin_isolated),
        )
      }
    }
  }
}

///|
/// The [CrossOriginIsolated] extended attribute must not be specified both on
/// a namespace member and its namespace or partial namespace.
fn check_is_valid_cross_origin_isolated_on_namespace(
  namespace_ : Namespace,
) -> Unit raise {
  let namespace_marked = namespace_.extended_attribute_list
    .iter()
    .any(is_valid_cross_origin_isolated)
  if namespace_marked {
    for member_ in namespace_.members {
      assert_false(
        member_.extended_attribute_list
        .iter()
        .any(is_valid_cross_origin_isolated),
      )
    }
  }
  for partial in namespace_.partials {
    if namespace_marked ||
      partial.extended_attribute_list.iter().any(is_valid_cross_origin_isolated) {
      for member_ in partial.members {
        assert_false(
          member_.extended_attribute_list
          .iter()
          .any(is_valid_cross_origin_isolated),
        )
      }
    }
  }
}

///|
/// An interface without the [CrossOriginIsolated] extended attribute must not inherit from another interface that does specify [CrossOriginIsolated].
fn check_interface_inheritance_no_cross_origin_isolated(
  interfaces : Array[Interface],
  interface : Interface,
) -> Unit raise {
  guard interface.inheritance is Some(inheritance) else { return }

  assert_false(
    inheritance.extended_attribute_list
    .iter()
    .any(is_valid_cross_origin_isolated),
  )

  check_interface_inheritance_no_cross_origin_isolated(interfaces, inheritance)
}
