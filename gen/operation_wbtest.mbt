///|
test "Operations without identifiers must be special operations" {
  let prefix = "[Exposed=*] interface A { "
  let suffix = " };"
  for
    (declaration, expected) in [
      ("long ();", false),
      ("static long ();", false),
      ("getter long (unsigned long index);", true),
      ("setter undefined (unsigned long index, long value);", true),
      ("deleter undefined (DOMString name);", true),
      ("long item();", true),
      ("getter long item(unsigned long index);", true),
      ("constructor();", true),
      ("stringifier;", true),
    ] {
    assert_eq(check_source(prefix + declaration + suffix), expected)
  }
}

///|
test "Operations without identifiers are checked in every declaration context" {
  for
    (source, expected) in [
      ("interface mixin M { long (); };", false),
      ("interface mixin M { long run(); };", true),
      ("[Exposed=*] interface A {}; partial interface A { long (); };", false),
      ("[Exposed=*] interface A {}; partial interface A { long run(); };", true),
      ("interface mixin M {}; partial interface mixin M { long (); };", false),
      ("interface mixin M {}; partial interface mixin M { long run(); };", true),
      ("[Exposed=*] namespace N { long (); };", false),
      ("[Exposed=*] namespace N { long run(); };", true),
      ("[Exposed=*] namespace N {}; partial namespace N { long (); };", false),
      ("[Exposed=*] namespace N {}; partial namespace N { long run(); };", true),
      ("callback interface C { undefined (); };", false),
      ("callback interface C { undefined run(); };", true),
    ] {
    assert_eq(check_source(source), expected)
  }
}

///|
test "Namespace operation identifiers cannot conflict with constants or attributes" {
  for
    source in [
      "[Exposed=*] namespace N { undefined f(); const long f = 1; };", "[Exposed=*] namespace N { readonly attribute long f; undefined f(); };",
      "[Exposed=*] namespace N { undefined f(); }; partial namespace N { readonly attribute long f; };",
      "partial namespace N { undefined f(); }; [Exposed=*] namespace N { const long f = 1; };",
      "[Exposed=*] namespace N {}; partial namespace N { undefined f(); const long f = 1; };",
      "[Exposed=*] namespace N {}; partial namespace N { undefined _f(); }; partial namespace N { readonly attribute long f; };",
    ] {
    assert_false(check_source(source), msg=source)
  }
}

///|
test "Namespace operation names can be reused across namespaces and overloads" {
  for
    source in [
      "[Exposed=*] namespace N { undefined f(); }; [Exposed=*] namespace M { const long f = 1; readonly attribute long g; }; partial namespace N { undefined g(); };",
      "[Exposed=*] namespace N { readonly attribute long g; undefined f(long value); }; partial namespace N { undefined f(DOMString value); };",
    ] {
    assert_true(check_source(source), msg=source)
  }
}

///|
test "Nullable operation return type identifiers must reference a type definition" {
  let operation = "[Exposed=*] interface A { _Result? run(); }; "
  for
    (definition, expected) in [
      ("[Exposed=*] interface Result {};", true),
      ("dictionary Result {};", true),
      ("enum Result { \"success\" };", true),
      ("callback Result = undefined ();", true),
      ("callback interface Result { undefined handle(); };", true),
      ("typedef long Result;", true),
      ("[Exposed=*] namespace Result {};", false),
      ("interface mixin Result {};", false),
      ("", false),
    ] {
    let source = operation + definition
    assert_eq(check_source(source), expected, msg=source)
  }
}

///|
test "Nullable operation return type identifiers are checked in every declaration context" {
  for
    source in [
      "[Exposed=*] interface A { Missing? run(); };", "[Exposed=*] interface A { static Missing? run(); };",
      "[Exposed=*] interface A { getter Missing? (unsigned long index); };", "[Exposed=*] interface A {}; partial interface A { Missing? run(); };",
      "interface mixin M { Missing? run(); };", "interface mixin M {}; partial interface mixin M { Missing? run(); };",
      "[Exposed=*] namespace N { Missing? run(); };", "[Exposed=*] namespace N {}; partial namespace N { Missing? run(); };",
      "callback interface C { Missing? run(); };",
    ] {
    assert_false(check_source(source), msg=source)
  }
}

///|
test "Operation argument type identifiers must reference an allowed definition" {
  for
    (definition, nullable_allowed, non_nullable_allowed) in [
      ("[Exposed=*] interface Target {};", true, true),
      ("enum Target { \"success\" };", true, true),
      ("callback Target = undefined ();", true, true),
      ("callback interface Target { undefined handle(); };", true, true),
      ("typedef long Target;", true, true),
      ("dictionary Target { required long count; };", false, true),
      (
        "dictionary Options { required long count; }; typedef Options Target;", false,
        true,
      ),
      ("[Exposed=*] namespace Target {};", false, false),
      ("interface mixin Target {};", false, false),
      ("", false, false),
    ] {
    for
      (suffix, expected) in [
        ("?", nullable_allowed),
        ("", non_nullable_allowed),
      ] {
      let source = "[Exposed=*] interface A { undefined run(_Target\{suffix} value); }; \{definition}"
      assert_eq(check_source(source), expected, msg=source)
    }
  }
}

///|
test "Nullable operation argument type identifiers are checked in every declaration context" {
  for
    source in [
      "[Exposed=*] interface A { undefined run(long count, Missing? value); };",
      "[Exposed=*] interface A { static undefined run(optional Missing? value); };",
      "[Exposed=*] interface A { getter object (unsigned long index); setter undefined (unsigned long index, Missing? value); };",
      "[Exposed=*] interface A {}; partial interface A { undefined run(Missing?... values); };",
      "interface mixin M { undefined run(Missing? value); };", "interface mixin M {}; partial interface mixin M { undefined run(Missing? value); };",
      "[Exposed=*] namespace N { undefined run(Missing? value); };", "[Exposed=*] namespace N {}; partial namespace N { undefined run(Missing? value); };",
      "callback interface C { undefined run(Missing? value); };",
    ] {
    assert_false(check_source(source), msg=source)
  }
}

///|
test "Operation arguments accept valid optional, variadic, and non-identifier nullable types" {
  let source =
    #|[Exposed=*] interface Target {};
    #|dictionary Options { required long count; };
    #|[Exposed=*] interface A {
    #|  undefined run(optional Target? value);
    #|  undefined collect(Target?... values);
    #|  undefined configure(Options options);
    #|  undefined setCount(long? count);
    #|};
  assert_true(check_source(source))
}

///|
test "Operation argument names must be unique within a declaration" {
  for
    (arguments, expected) in [
      ("", true),
      ("long value", true),
      ("long value, long value", false),
      ("long value, long other, long _value", false),
      ("long value, optional long _value = 0", false),
      ("long _value, long... value", false),
      ("long value, long Value", true),
      ("long constructor, long toString", true),
    ] {
    let source = "[Exposed=*] interface A { undefined run(\{arguments}); };"
    assert_eq(check_source(source), expected, msg=source)
  }
}

///|
test "Operation argument keywords and their escaped spellings have the same name" {
  for
    keyword in [
      "attribute", "callback", "const", "constructor", "deleter", "dictionary", "enum",
      "getter", "includes", "inherit", "interface", "iterable", "maplike", "mixin",
      "namespace", "partial", "readonly", "required", "setlike", "setter", "static",
      "stringifier", "typedef", "unrestricted",
    ] {
    let repeated = "[Exposed=*] interface A { undefined run(long \{keyword}, long \{keyword}); };"
    let escaped = "[Exposed=*] interface A { undefined run(long \{keyword}, long _\{keyword}); };"
    assert_false(check_source(repeated), msg=repeated)
    assert_false(check_source(escaped), msg=escaped)
  }
  assert_true(
    check_source(
      "[Exposed=*] interface A { undefined run(long includes, long _required); };",
    ),
  )
}

///|
test "Operation argument names can be reused in separate declarations" {
  let source =
    #|[Exposed=*] interface A {
    #|  undefined run(long value);
    #|  static undefined run(long value);
    #|  undefined stop(long value);
    #|};
    #|partial interface A { undefined run(DOMString _value); };
  assert_true(check_source(source))
}

///|
test "An operation can only have a variadic argument at the end" {
  for
    (arguments, expected) in [
      ("", true),
      ("long count, long value", true),
      ("long... values", true),
      ("long count, long... values", true),
      ("optional long count = 0, long... values", true),
      ("long... values, long count", false),
      ("long count, long... values, optional long limit = 0", false),
      ("long... first, long... second", false),
    ] {
    let source = "[Exposed=*] interface A { undefined run(\{arguments}); };"
    assert_eq(check_source(source), expected, msg=source)
  }
}
