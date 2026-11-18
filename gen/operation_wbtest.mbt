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
      ("namespace N { long (); };", false),
      ("namespace N { long run(); };", true),
      ("namespace N {}; partial namespace N { long (); };", false),
      ("namespace N {}; partial namespace N { long run(); };", true),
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
