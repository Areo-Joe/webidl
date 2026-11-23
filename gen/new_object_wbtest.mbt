///|
test "NewObject requires a regular or static operation returning an interface or promise" {
  let definitions = "[Exposed=*] interface Node {}; dictionary Options {}; callback interface Handler { undefined run(); }; typedef Node Result; typedef Node? NullableResult; typedef Promise<undefined> Pending;"
  for
    (operation, expected) in [
      ("Node make();", true),
      ("static Node make();", true),
      ("Promise<undefined> make();", true),
      ("static Promise<Node?> make();", true),
      ("Result make();", true),
      ("Pending make();", true),
      ("getter Node lookup(unsigned long index);", true),
      ("getter Node (unsigned long index);", false),
      ("Node? make();", false),
      ("Result? make();", false),
      ("NullableResult make();", false),
      ("Options make();", false),
      ("Handler make();", false),
      ("Missing make();", false),
      ("object make();", false),
      ("long make();", false),
      ("(Node or DOMString) make();", false),
    ] {
    assert_eq(
      check_source(
        definitions +
        "[Exposed=*] interface A { [NewObject] " +
        operation +
        " };",
      ),
      expected,
    )
  }
}

///|
test "NewObject return type checking reaches other operation declarations" {
  for
    (source, expected) in [
      (
        "[Exposed=*] interface A {}; partial interface A { [NewObject] long make(); };",
        false,
      ),
      ("interface mixin M { [NewObject] Promise<long> make(); };", true),
      (
        "interface mixin M {}; partial interface mixin M { [NewObject] long make(); };",
        false,
      ),
      ("[Exposed=*] namespace N { [NewObject] Promise<long> make(); };", true),
      (
        "[Exposed=*] namespace N {}; partial namespace N { [NewObject] long make(); };",
        false,
      ),
      ("callback interface C { [NewObject] long make(); };", false),
      ("[Exposed=*] interface A { [NewObject=Name] long make(); };", true),
    ] {
    assert_eq(check_source(source), expected)
  }
}
