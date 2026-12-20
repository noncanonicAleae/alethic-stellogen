open Base
open Stellogen
open Constellation
open Constellation.Raw

let star ?(bans = []) content : Raw.star = { content; bans }

let v name = to_var name

let cons hd tl = func "%cons" [ hd; tl ]

let nil = const "%nil"

(* 1. Trees only: cycles / internal cuts are never closed *)
let test_trees_only () =
  (* D = { [(+a X) (+b X)] }, G = { [(-a X) (-b X) (%wo X)] }
     Forms an infinite alternating tree; must NOT close an internal cut. *)
  let design = [ star [ pfunc "a" [ v "X" ]; pfunc "b" [ v "X" ] ] ] in
  let gardien =
    [ star [ nfunc "a" [ v "X" ]; nfunc "b" [ v "X" ]; func "%wo" [ v "X" ] ] ]
  in
  let config = { Wo.bound = 10; max_nodes = 1000 } in
  match Wo.check_orthogonal ~config design gardien with
  | Error Wo.Sn_not_established -> ()
  | Error other ->
    Alcotest.fail
      ("expected Sn_not_established, got: " ^ Wo.string_of_failure other)
  | Ok _ -> Alcotest.fail "expected cycle to fail, not succeed"

(* 2. Dead diagrams dropped *)
let test_dead_diagram_dropped () =
  (* D = { [(+a X)]; [(+a X) (+dead X)] }, G = { [(-a X) (%wo X)] } *)
  let design =
    [ star [ pfunc "a" [ v "X" ] ]
    ; star [ pfunc "a" [ v "X" ]; pfunc "dead" [ v "X" ] ]
    ]
  in
  let gardien = [ star [ nfunc "a" [ v "X" ]; func "%wo" [ v "X" ] ] ] in
  match Wo.check_orthogonal design gardien with
  | Ok [ ([], diag) ] ->
    Alcotest.(check int) "2 vertices" 2 (List.length diag.vertices);
    let design_verts =
      List.filter diag.vertices ~f:(fun v -> Wo.equal_side v.side Wo.Design)
    in
    Alcotest.(check int) "1 design vertex" 1 (List.length design_verts);
    Alcotest.(check int)
      "used star 0" 0
      (List.hd_exn design_verts).star_index
  | Ok _ -> Alcotest.fail "expected single default switching"
  | Error e -> Alcotest.fail ("unexpected error: " ^ Wo.string_of_failure e)

(* 3. Closed component detected *)
let test_closed_component () =
  (* D = { [(+a X)]; [(+c X)] }, G = { [(-a X) (%wo X)]; [(-c X)] } *)
  let design =
    [ star [ pfunc "a" [ v "X" ] ]; star [ pfunc "c" [ v "X" ] ] ]
  in
  let gardien =
    [ star [ nfunc "a" [ v "X" ]; func "%wo" [ v "X" ] ]
    ; star [ nfunc "c" [ v "X" ] ]
    ]
  in
  match Wo.check_orthogonal design gardien with
  | Error (Wo.Closed_component { star_index = 1; _ }) -> ()
  | Error other ->
    Alcotest.fail
      ("expected Closed_component from star 1, got: "
     ^ Wo.string_of_failure other )
  | Ok _ -> Alcotest.fail "expected Closed_component, got Ok"

(* 4. Non-termination hits sn_not_established at bound *)
let test_bound_non_termination () =
  (* D = { [(+a X) (+b (s X))] }, G = { [(-a X) (%wo X)]; [(-b X) (-a X)] } *)
  let design =
    [ star [ pfunc "a" [ v "X" ]; pfunc "b" [ func "s" [ v "X" ] ] ] ]
  in
  let gardien =
    [ star [ nfunc "a" [ v "X" ]; func "%wo" [ v "X" ] ]
    ; star [ nfunc "b" [ v "X" ]; nfunc "a" [ v "X" ] ]
    ]
  in
  let config = { Wo.bound = 6; max_nodes = 1000 } in
  match Wo.check_orthogonal ~config design gardien with
  | Error Wo.Sn_not_established -> ()
  | Error other ->
    Alcotest.fail
      ("expected Sn_not_established, got: " ^ Wo.string_of_failure other)
  | Ok _ -> Alcotest.fail "expected Sn_not_established, got Ok"

(* 5. Superposed test: results grouped per switching *)
let test_superposed_switchings () =
  let tranche = func "n" [ const "t0" ] in
  let design =
    [ star [ pfunc "a" [ v "X" ]; pfunc "b" [ cons (const "l") (v "X") ] ]
    ; star [ pfunc "a" [ v "X" ]; pfunc "b" [ cons (const "r") (v "X") ] ]
    ]
  in
  let gardien =
    [ star [ nfunc "a" [ v "X" ]; func "%wo" [ v "X" ] ]
    ; star
        ~bans:[ Incomp (tranche, const "1") ]
        [ nfunc "b" [ cons (const "l") (v "X") ] ]
    ; star
        ~bans:[ Incomp (tranche, const "2") ]
        [ nfunc "b" [ cons (const "r") (v "X") ] ]
    ]
  in
  (* Both switchings succeed with 1 diagram each *)
  ( match Wo.check_orthogonal design gardien with
  | Ok pairs ->
    Alcotest.(check int) "2 switchings" 2 (List.length pairs)
  | Error e -> Alcotest.fail ("unexpected error: " ^ Wo.string_of_failure e) );
  (* Missing one branch -> No_diagram in switching 2 *)
  let incomplete_design = [ List.hd_exn design ] in
  ( match Wo.check_orthogonal incomplete_design gardien with
  | Error (Wo.No_diagram { switching = [ (_, k) ] }) ->
    Alcotest.(check bool) "missing switching is 2" true (equal_ray k (const "2"))
  | Error other ->
    Alcotest.fail ("expected No_diagram for 2, got: " ^ Wo.string_of_failure other)
  | Ok _ -> Alcotest.fail "expected No_diagram, got Ok" );
  (* Explicit switching mode *)
  match
    Wo.check_orthogonal
      ~explicit_switching:[ (tranche, const "1") ]
      incomplete_design gardien
  with
  | Ok [ _ ] -> ()
  | Ok _ -> Alcotest.fail "expected 1 explicit switching result"
  | Error e -> Alcotest.fail ("explicit switching failed: " ^ Wo.string_of_failure e)

(* 6. Provenance: instantiated vertices listed per diagram *)
let test_provenance_and_cerberus () =
  let design = [ star [ pfunc "%fu" [ v "X" ] ] ] in
  (* Trivial cerberus [(%wo X)] *)
  let trivial_cerberus = [ star [ func "%wo" [ v "X" ] ] ] in
  ( match Wo.check_orthogonal ~cerberus:true design trivial_cerberus with
  | Ok [ ([], diag) ] ->
    let design_verts =
      List.filter diag.vertices ~f:(fun v -> Wo.equal_side v.side Wo.Design)
    in
    Alcotest.(check int) "0 design vertices" 0 (List.length design_verts);
    Alcotest.(check int) "1 petiole vertex" 1 (List.length diag.vertices)
  | Ok _ -> Alcotest.fail "expected single diagram"
  | Error e -> Alcotest.fail ("trivial cerberus failed: " ^ Wo.string_of_failure e) );
  (* Two-headed cerberus uses two instantiated copies of D *)
  let two_head_cerberus =
    [ star
        [ nfunc "%fu" [ cons (const "k1") (v "X") ]
        ; nfunc "%fu" [ cons (const "k2") (v "X") ]
        ; func "%wo" [ v "X" ]
        ]
    ]
  in
  match Wo.check_orthogonal ~cerberus:true design two_head_cerberus with
  | Ok [ ([], diag) ] ->
    let design_verts =
      List.filter diag.vertices ~f:(fun v -> Wo.equal_side v.side Wo.Design)
    in
    Alcotest.(check int) "2 design vertices" 2 (List.length design_verts);
    (* Each design vertex should have its ray instantiated with k1 / k2 *)
    let heads =
      List.map design_verts ~f:(fun v ->
        match v.rays with
        | [ StellarRays.Func ((Pos, "%fu"), [ StellarRays.Func ((Null, "%cons"), [ k; _ ]) ]) ]
          ->
          Pretty.string_of_ray k
        | _ -> "unexpected" )
    in
    Alcotest.(check (list string)) "instantiated keys" [ "k1"; "k2" ] heads
  | Ok _ -> Alcotest.fail "expected single diagram"
  | Error e -> Alcotest.fail ("two-head cerberus failed: " ^ Wo.string_of_failure e)

(* 7. Side polarity and bad residue diagnostics *)
let test_side_polarity_and_bad_residue () =
  let bad_design = [ star [ nfunc "a" [ v "X" ] ] ] in
  let good_gardien = [ star [ nfunc "a" [ v "X" ]; func "%wo" [ v "X" ] ] ] in
  ( match Wo.check_orthogonal bad_design good_gardien with
  | Error (Wo.Side_polarity _) -> ()
  | _ -> Alcotest.fail "expected Side_polarity for negative design ray" );
  (* Residue instantiated to constant -> Bad_residue *)
  let const_design = [ star [ pfunc "a" [ const "c" ] ] ] in
  match Wo.check_orthogonal const_design good_gardien with
  | Error (Wo.Bad_residue _) -> ()
  | Error other ->
    Alcotest.fail ("expected Bad_residue, got: " ^ Wo.string_of_failure other)
  | Ok _ -> Alcotest.fail "expected Bad_residue, got Ok"

(* 8. Lexer accepts %wo, %fu, %norm and still rejects other %-names *)
let test_lexer_percent_primitives () =
  let parse_str s =
    let lexbuf = Sedlexing.Utf8.from_string s in
    Sedlexing.set_position lexbuf
      { Lexing.pos_fname = "<test>"; pos_lnum = 1; pos_bol = 0; pos_cnum = 0 };
    Stellogen_parsing.parse_with_error "<test>" lexbuf
  in
  let _ = parse_str "[(+%fu X) (-%wo (%norm X)) (%wo X)]" in
  let rejected =
    let lexbuf = Sedlexing.Utf8.from_string "(%wofoo X)" in
    Sedlexing.set_position lexbuf
      { Lexing.pos_fname = "<test>"; pos_lnum = 1; pos_bol = 0; pos_cnum = 0 };
    try
      ignore (Lexer.read lexbuf);
      ignore (Lexer.read lexbuf);
      false
    with Lexer.LexerError _ -> true
  in
  Alcotest.(check bool) "%wofoo rejected" true rejected;
  ignore nil

let () =
  Alcotest.run "Wo normaliser (T10)"
    [ ( "wo-normalise"
      , [ Alcotest.test_case "trees only (no internal cut)" `Quick
            test_trees_only
        ; Alcotest.test_case "dead diagrams dropped" `Quick
            test_dead_diagram_dropped
        ; Alcotest.test_case "closed component detected" `Quick
            test_closed_component
        ; Alcotest.test_case "non-termination hits bound" `Quick
            test_bound_non_termination
        ; Alcotest.test_case "superposed switchings" `Quick
            test_superposed_switchings
        ; Alcotest.test_case "provenance and cerberus (!D)" `Quick
            test_provenance_and_cerberus
        ; Alcotest.test_case "side polarity and bad residue" `Quick
            test_side_polarity_and_bad_residue
        ; Alcotest.test_case "lexer %wo/%fu/%norm" `Quick
            test_lexer_percent_primitives
        ] )
    ]
