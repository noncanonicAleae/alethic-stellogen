open Base
open Stellogen
open Constellation
open Constellation.Raw

let star ?(bans = []) content : Raw.star = { content; bans }

let v name = to_var name

let cons hd tl = func "%cons" [ hd; tl ]

let norm t = func "%norm" [ t ]

(* ============================================================
   T1: Weights of single stars (Wo Def. 18)
   ============================================================ *)

let test_t1_single_star_weights () =
  (* ⟦フ⟧ -> 1 *)
  let s_fu = star [ pfunc "%fu" [ v "X" ] ] in
  Alcotest.(check int) "⟦フ⟧" 1 (Weight.star_weight s_fu);
  (* ⟦フ, フ⟧ -> 0 *)
  let s_fu_fu =
    star [ pfunc "%fu" [ cons (const "l") (v "X") ]; pfunc "%fu" [ cons (const "r") (v "X") ] ]
  in
  Alcotest.(check int) "⟦フ, フ⟧" 0 (Weight.star_weight s_fu_fu);
  (* ⟦フ, ヲ⟧ -> -1 *)
  let s_fu_wo = star [ pfunc "%fu" [ v "X" ]; pfunc "%wo" [ norm (v "X") ] ] in
  Alcotest.(check int) "⟦フ, ヲ⟧" (-1) (Weight.star_weight s_fu_wo);
  (* Purely normative star -> 0 *)
  let s_norm =
    star [ pfunc "%wo" [ norm (v "X") ]; pfunc "g" [ norm (v "X") ] ]
  in
  Alcotest.(check int) "purely normative" 0 (Weight.star_weight s_norm);
  (* ⟦p, q, r⟧ -> -1 *)
  let s_pqr =
    star [ pfunc "p" [ v "X" ]; pfunc "q" [ v "X" ]; pfunc "r" [ v "X" ] ]
  in
  Alcotest.(check int) "⟦p, q, r⟧" (-1) (Weight.star_weight s_pqr);
  (* Instantiation with %norm turns an alethic ray normative *)
  let s_inst = star [ pfunc "p" [ norm (const "a") ] ] in
  Alcotest.(check bool)
    "instantiated with %norm is normative" true
    (Weight.equal_ray_class (Weight.classify_star s_inst) Weight.Normative);
  Alcotest.(check int) "normative unary star" 0 (Weight.star_weight s_inst)

(* ============================================================
   T2: Weight under cut, all five cases (QCheck, Wo §3.2.6)
   ============================================================ *)

let mk_alethic_rays prefix count =
  List.init count ~f:(fun i ->
    pfunc (prefix ^ Int.to_string i) [ v "X" ] )

let mk_norm_rays prefix count =
  List.init count ~f:(fun i ->
    pfunc (prefix ^ Int.to_string i) [ norm (v "X") ] )

let run_qcheck_exn test =
  match QCheck_base_runner.run_tests [ test ] with
  | 0 -> ()
  | _ -> Alcotest.fail "QCheck property failed"

let test_t2_weight_under_cut () =
  let gen_pos = QCheck.Gen.int_range 1 6 in
  let gen_nat = QCheck.Gen.int_range 0 6 in
  let cut_alethic = pfunc "cut" [ v "X" ] in
  let cut_norm = pfunc "cut" [ norm (v "X") ] in
  (* 1. A + A ~> A: before = 2 - (m + n), after = 2 - (m + n) *)
  let prop_aa =
    QCheck.Test.make ~count:100 ~name:"A + A ~> A"
      QCheck.(make (Gen.pair gen_pos gen_pos))
      (fun (m, n) ->
        let s1 = star (mk_alethic_rays "a" m @ [ cut_alethic ]) in
        let s2 = star (cut_alethic :: mk_alethic_rays "b" n) in
        let s3 = star (mk_alethic_rays "a" m @ mk_alethic_rays "b" n) in
        let before = Weight.star_weight s1 + Weight.star_weight s2 in
        let after = Weight.star_weight s3 in
        before = 2 - (m + n) && after = 2 - (m + n) && after >= before )
  in
  (* 2. A + N ~> N: cut ray is alethic; s1 has m alethic + cut, s2 has
     l_rem alethic + cut (= l = l_rem + 1 total alethic) + n_norm >= 1 normative.
     Recomputed from Def. 18: before = 1 - (m + l), after = 1 - (m + l). *)
  let prop_an =
    QCheck.Test.make ~count:100 ~name:"A + N ~> N"
      QCheck.(make (Gen.triple gen_pos gen_nat gen_pos))
      (fun (m, l_rem, n_norm) ->
        let l = l_rem + 1 in
        let s1 = star (mk_alethic_rays "a" m @ [ cut_alethic ]) in
        let s2 =
          star
            ( (cut_alethic :: mk_alethic_rays "b" l_rem)
            @ mk_norm_rays "nb" n_norm )
        in
        let s3 =
          star
            ( mk_alethic_rays "a" m
            @ mk_alethic_rays "b" l_rem
            @ mk_norm_rays "nb" n_norm )
        in
        let before = Weight.star_weight s1 + Weight.star_weight s2 in
        let after = Weight.star_weight s3 in
        before = 1 - (m + l) && after = 1 - (m + l) && after >= before )
  in
  (* 3. N + A ~> N: symmetric to A + N ~> N *)
  let prop_na =
    QCheck.Test.make ~count:100 ~name:"N + A ~> N"
      QCheck.(make (Gen.triple gen_nat gen_pos gen_pos))
      (fun (k_rem, n_norm, n) ->
        let k = k_rem + 1 in
        let s1 =
          star
            ( mk_alethic_rays "a" k_rem
            @ mk_norm_rays "na" n_norm
            @ [ cut_alethic ] )
        in
        let s2 = star (cut_alethic :: mk_alethic_rays "b" n) in
        let s3 =
          star
            ( mk_alethic_rays "a" k_rem
            @ mk_norm_rays "na" n_norm
            @ mk_alethic_rays "b" n )
        in
        let before = Weight.star_weight s1 + Weight.star_weight s2 in
        let after = Weight.star_weight s3 in
        before = 1 - (k + n) && after = 1 - (k + n) && after >= before )
  in
  (* 4a. N + N ~> N with normative cut rays: before = -(k + l), after = -(k + l) *)
  let prop_nn_n_norm_cut =
    QCheck.Test.make ~count:100 ~name:"N + N ~> N (normative cut)"
      QCheck.(
        make
          (Gen.quad gen_nat gen_nat gen_pos gen_nat))
      (fun (k, l, m_norm, n_norm) ->
        let s1 =
          star (mk_alethic_rays "a" k @ mk_norm_rays "na" m_norm @ [ cut_norm ])
        in
        let s2 =
          star
            ((cut_norm :: mk_alethic_rays "b" l) @ mk_norm_rays "nb" n_norm)
        in
        let s3 =
          star
            ( mk_alethic_rays "a" k
            @ mk_norm_rays "na" m_norm
            @ mk_alethic_rays "b" l
            @ mk_norm_rays "nb" n_norm )
        in
        let before = Weight.star_weight s1 + Weight.star_weight s2 in
        let after = Weight.star_weight s3 in
        before = -(k + l) && after = -(k + l) && after >= before )
  in
  (* 4b. N + N ~> N with alethic cut rays: before = -(k + l), after = 2 - (k + l) *)
  let prop_nn_n_alethic_cut =
    QCheck.Test.make ~count:100 ~name:"N + N ~> N (alethic cut)"
      QCheck.(
        make
          (Gen.quad gen_nat gen_nat gen_pos gen_pos))
      (fun (k_rem, l_rem, m_norm, n_norm) ->
        let k = k_rem + 1 in
        let l = l_rem + 1 in
        let s1 =
          star
            ( mk_alethic_rays "a" k_rem
            @ mk_norm_rays "na" m_norm
            @ [ cut_alethic ] )
        in
        let s2 =
          star
            ( (cut_alethic :: mk_alethic_rays "b" l_rem)
            @ mk_norm_rays "nb" n_norm )
        in
        let s3 =
          star
            ( mk_alethic_rays "a" k_rem
            @ mk_norm_rays "na" m_norm
            @ mk_alethic_rays "b" l_rem
            @ mk_norm_rays "nb" n_norm )
        in
        let before = Weight.star_weight s1 + Weight.star_weight s2 in
        let after = Weight.star_weight s3 in
        before = -(k + l) && after = 2 - (k + l) && after >= before )
  in
  (* 5. N + N ~> A (normative cut rays were the only normative rays):
     before = -(k + l), after = 2 - (k + l) *)
  let prop_nn_a =
    QCheck.Test.make ~count:100 ~name:"N + N ~> A"
      QCheck.(make (Gen.pair gen_pos gen_nat))
      (fun (k, l) ->
        let s1 = star (mk_alethic_rays "a" k @ [ cut_norm ]) in
        let s2 = star (cut_norm :: mk_alethic_rays "b" l) in
        let s3 = star (mk_alethic_rays "a" k @ mk_alethic_rays "b" l) in
        let before = Weight.star_weight s1 + Weight.star_weight s2 in
        let after = Weight.star_weight s3 in
        before = -(k + l) && after = 2 - (k + l) && after >= before )
  in
  List.iter
    [ prop_aa
    ; prop_an
    ; prop_na
    ; prop_nn_n_norm_cut
    ; prop_nn_n_alethic_cut
    ; prop_nn_a
    ]
    ~f:run_qcheck_exn

(* ============================================================
   T3: Random correct MLL nets on alethic atoms (QCheck)
   Euler-Poincare: ϖ(D_E) + ϖ(E_D^-) = 2 in every diagram
   ============================================================ *)

(** Generate a random correct bipartite tree of alethic stars:
    design stars (positive) and gardien stars (negative, star 0 carries %wo). *)
let gen_alethic_mll_pair : (Raw.constellation * Raw.constellation) QCheck.Gen.t
  =
  let open QCheck.Gen in
  let* steps = int_range 0 12 in
  let rec grow next_atom design gardien remaining =
    if remaining = 0 then return (design, gardien)
    else
      let* expand_design = bool in
      let* arity = int_range 1 3 in
      if expand_design then
        let* idx = int_range 0 (List.length design - 1) in
        let new_atoms =
          List.init arity ~f:(fun k -> "p" ^ Int.to_string (next_atom + k))
        in
        let design' =
          List.mapi design ~f:(fun i s ->
            if i = idx then
              { s with
                content =
                  s.content @ List.map new_atoms ~f:(fun a -> pfunc a [ v "X" ])
              }
            else s )
        in
        let new_gardiens =
          List.map new_atoms ~f:(fun a -> star [ nfunc a [ v "X" ] ])
        in
        grow (next_atom + arity) design' (gardien @ new_gardiens) (remaining - 1)
      else
        let* idx = int_range 0 (List.length gardien - 1) in
        let new_atoms =
          List.init arity ~f:(fun k -> "p" ^ Int.to_string (next_atom + k))
        in
        let gardien' =
          List.mapi gardien ~f:(fun i s ->
            if i = idx then
              { s with
                content =
                  s.content @ List.map new_atoms ~f:(fun a -> nfunc a [ v "X" ])
              }
            else s )
        in
        let new_designs =
          List.map new_atoms ~f:(fun a -> star [ pfunc a [ v "X" ] ])
        in
        grow (next_atom + arity) (design @ new_designs) gardien' (remaining - 1)
  in
  let init_design = [ star [ pfunc "p0" [ v "X" ] ] ] in
  let init_gardien = [ star [ nfunc "p0" [ v "X" ]; func "%wo" [ v "X" ] ] ] in
  grow 1 init_design init_gardien steps

let test_t3_euler_poincare () =
  let prop =
    QCheck.Test.make ~count:100 ~name:"Euler-Poincare ϖ(D_E) + ϖ(E_D^-) = 2"
      (QCheck.make gen_alethic_mll_pair)
      (fun (design, gardien) ->
        match Wo.check_orthogonal design gardien with
        | Ok [ ([], diag) ] ->
          let w_d = Weight.constellation_weight (Weight.design_constellation diag) in
          let w_e =
            Weight.constellation_weight (Weight.pruned_gardien_constellation diag)
          in
          w_d + w_e = 2
        | _ -> false )
  in
  run_qcheck_exn prop

(* ============================================================
   T4: TS IV §3.3 — p ⊸ p, p ⅋ q ⅋ r, (p ⅋ q ⅋ r) ⊗ s
   ============================================================ *)

let test_t4_ts4_multiplicatives () =
  let trivial_cerb = [ star [ func "%wo" [ v "X" ] ] ] in
  (* 1. Identity proof of p ⊸ p (~p ⅋ p): visible *)
  let id_p = [ star [ pfunc "p1" [ v "X" ]; pfunc "p2" [ v "X" ] ] ] in
  let dogs_p_lolli_p =
    [ [ star [ nfunc "p1" [ v "X" ]; func "%wo" [ v "X" ] ]
      ; star [ nfunc "p2" [ v "X" ] ]
      ]
    ; [ star [ nfunc "p2" [ v "X" ]; func "%wo" [ v "X" ] ]
      ; star [ nfunc "p1" [ v "X" ] ]
      ]
    ]
  in
  ( match
      Weight.check_visible ~dogs:dogs_p_lolli_p ~cerberi:[ trivial_cerb ] id_p
    with
  | Ok entries ->
    Alcotest.(check bool)
      "all gains 0" true
      (List.for_all entries ~f:(fun e -> e.weight = 0))
  | Error e ->
    Alcotest.fail ("p ⊸ p should be visible: " ^ Weight.string_of_truth_failure e) );
  (* 2. Only proof of p ⅋ q ⅋ r: invisible (axiom weighs -1) *)
  let d_pqr =
    [ star [ pfunc "p" [ v "X" ]; pfunc "q" [ v "X" ]; pfunc "r" [ v "X" ] ] ]
  in
  let dogs_pqr =
    [ [ star [ nfunc "p" [ v "X" ]; func "%wo" [ v "X" ] ]
      ; star [ nfunc "q" [ v "X" ] ]
      ; star [ nfunc "r" [ v "X" ] ]
      ]
    ; [ star [ nfunc "q" [ v "X" ]; func "%wo" [ v "X" ] ]
      ; star [ nfunc "p" [ v "X" ] ]
      ; star [ nfunc "r" [ v "X" ] ]
      ]
    ; [ star [ nfunc "r" [ v "X" ]; func "%wo" [ v "X" ] ]
      ; star [ nfunc "p" [ v "X" ] ]
      ; star [ nfunc "q" [ v "X" ] ]
      ]
    ]
  in
  ( match
      Weight.check_invisible ~dogs:dogs_pqr ~cerberi:[ trivial_cerb ] d_pqr
    with
  | Ok _ -> ()
  | Error e ->
    Alcotest.fail
      ("p ⅋ q ⅋ r should be invisible: " ^ Weight.string_of_truth_failure e) );
  (* 3. Design of (p ⅋ q ⅋ r) ⊗ s: visible (-1 + 1 = 0) *)
  let d_pqr_tens_s =
    [ star [ pfunc "p" [ v "X" ]; pfunc "q" [ v "X" ]; pfunc "r" [ v "X" ] ]
    ; star [ pfunc "s" [ v "X" ] ]
    ]
  in
  let dogs_pqr_tens_s =
    [ [ star [ nfunc "p" [ v "X" ]; nfunc "s" [ v "X" ]; func "%wo" [ v "X" ] ]
      ; star [ nfunc "q" [ v "X" ] ]
      ; star [ nfunc "r" [ v "X" ] ]
      ]
    ; [ star [ nfunc "q" [ v "X" ]; nfunc "s" [ v "X" ]; func "%wo" [ v "X" ] ]
      ; star [ nfunc "p" [ v "X" ] ]
      ; star [ nfunc "r" [ v "X" ] ]
      ]
    ; [ star [ nfunc "r" [ v "X" ]; nfunc "s" [ v "X" ]; func "%wo" [ v "X" ] ]
      ; star [ nfunc "p" [ v "X" ] ]
      ; star [ nfunc "q" [ v "X" ] ]
      ]
    ]
  in
  match
    Weight.check_visible ~dogs:dogs_pqr_tens_s ~cerberi:[ trivial_cerb ]
      d_pqr_tens_s
  with
  | Ok entries ->
    Alcotest.(check bool)
      "all gains >= 0" true
      (List.for_all entries ~f:(fun e -> e.weight = 0))
  | Error e ->
    Alcotest.fail
      ("(p ⅋ q ⅋ r) ⊗ s should be visible: " ^ Weight.string_of_truth_failure e)

(* ============================================================
   T5: Designs of フ and ヲ against their surmois (Wo §3.2.4, §4.1.1)
   ============================================================ *)

let test_t5_fu_and_wo_visible () =
  let trivial_cerb = [ star [ func "%wo" [ v "X" ] ] ] in
  (* フ *)
  let d_fu = [ star [ pfunc "%fu" [ v "X" ] ] ] in
  let dog_fu = [ star [ nfunc "%fu" [ v "X" ]; func "%wo" [ v "X" ] ] ] in
  ( match Weight.check_visible ~dogs:[ dog_fu ] ~cerberi:[ trivial_cerb ] d_fu with
  | Ok [ dog_e; cerb_e ] ->
    Alcotest.(check int) "フ dog gain" 1 dog_e.weight;
    Alcotest.(check int) "フ cerberus gain" 0 cerb_e.weight
  | Ok _ -> Alcotest.fail "expected 2 entries for フ"
  | Error e ->
    Alcotest.fail ("フ should be visible: " ^ Weight.string_of_truth_failure e) );
  (* ヲ *)
  let d_wo = [ star [ pfunc "%wo" [ norm (v "X") ] ] ] in
  let dog_wo =
    [ star [ nfunc "%wo" [ norm (v "X") ]; func "%wo" [ v "X" ] ] ]
  in
  match Weight.check_visible ~dogs:[ dog_wo ] ~cerberi:[ trivial_cerb ] d_wo with
  | Ok [ dog_e; cerb_e ] ->
    Alcotest.(check int) "ヲ dog gain" 0 dog_e.weight;
    Alcotest.(check int) "ヲ cerberus gain" 0 cerb_e.weight
  | Ok _ -> Alcotest.fail "expected 2 entries for ヲ"
  | Error e ->
    Alcotest.fail ("ヲ should be visible: " ^ Weight.string_of_truth_failure e)

(* ============================================================
   T6: Equivalence ⟦を'(x), ふ(x)⟧ between フ and ヲ (Wo §4.1.1)
   ============================================================ *)

let test_t6_fu_wo_equivalence_invisible () =
  let d_eq = [ star [ pfunc "%wo" [ norm (v "X") ]; pfunc "%fu" [ v "X" ] ] ] in
  let dogs =
    [ [ star [ nfunc "%wo" [ norm (v "X") ]; func "%wo" [ v "X" ] ]
      ; star [ nfunc "%fu" [ v "X" ] ]
      ]
    ; [ star [ nfunc "%fu" [ v "X" ]; func "%wo" [ v "X" ] ]
      ; star [ nfunc "%wo" [ norm (v "X") ] ]
      ]
    ]
  in
  match Weight.check_invisible ~dogs d_eq with
  | Ok entries ->
    Alcotest.(check bool)
      "all gains -1" true
      (List.for_all entries ~f:(fun e -> e.weight = -1))
  | Error e ->
    Alcotest.fail
      ("⟦を'(x), ふ(x)⟧ should be invisible: " ^ Weight.string_of_truth_failure e)

(* ============================================================
   T7: Designs of 0 := !(フ ⅋ ヲ) ⊗ ヲ (Wo §4.1.3)
   ============================================================ *)

let test_t7_zero_invisible () =
  (* !(フ ⅋ ヲ) star + ヲ star *)
  let d_zero =
    [ star
        [ pfunc "%fu" [ cons (v "Z") (v "X") ]
        ; pfunc "%wo" [ norm (cons (v "Z") (v "X")) ]
        ]
    ; star [ pfunc "%wo" [ norm (func "t2" [ v "X" ]) ] ]
    ]
  in
  (* Dog derelicts !(フ ⅋ ヲ) at constant a and connects tensor with ヲ *)
  let dog_zero =
    [ star
        [ nfunc "%fu" [ cons (const "a") (v "X") ]
        ; nfunc "%wo" [ norm (func "t2" [ v "X" ]) ]
        ; func "%wo" [ v "X" ]
        ]
    ; star [ nfunc "%wo" [ norm (cons (const "a") (v "X")) ] ]
    ]
  in
  match Weight.check_invisible ~dogs:[ dog_zero ] d_zero with
  | Ok [ e ] -> Alcotest.(check int) "0 gain is -1" (-1) e.weight
  | Ok _ -> Alcotest.fail "expected 1 entry"
  | Error e ->
    Alcotest.fail ("0 should be invisible: " ^ Weight.string_of_truth_failure e)

(* ============================================================
   T8: Proof of 2 ≠ 1 (Tenons et mortaises, slide 5)
   ⟦フ⟧ + ⟦フ, フ⟧ + ⟦フ, ヲ⟧ = 1 + 0 - 1 = 0 -> visible
   ============================================================ *)

let test_t8_two_neq_one_visible () =
  let d =
    [ star [ pfunc "%fu" [ cons (const "c1") (v "X") ] ]
    ; star
        [ pfunc "%fu" [ cons (const "c2") (v "X") ]
        ; pfunc "%fu" [ cons (const "c3") (v "X") ]
        ]
    ; star
        [ pfunc "%fu" [ cons (const "c4") (v "X") ]
        ; pfunc "%wo" [ norm (cons (const "c5") (v "X")) ]
        ]
    ]
  in
  let dog =
    [ star
        [ nfunc "%fu" [ cons (const "c1") (v "X") ]
        ; nfunc "%fu" [ cons (const "c2") (v "X") ]
        ; nfunc "%fu" [ cons (const "c4") (v "X") ]
        ; func "%wo" [ v "X" ]
        ]
    ; star [ nfunc "%fu" [ cons (const "c3") (v "X") ] ]
    ; star [ nfunc "%wo" [ norm (cons (const "c5") (v "X")) ] ]
    ]
  in
  match Weight.check_visible ~dogs:[ dog ] d with
  | Ok [ e ] -> Alcotest.(check int) "2 ≠ 1 gain is 0" 0 e.weight
  | Ok _ -> Alcotest.fail "expected 1 entry"
  | Error e ->
    Alcotest.fail
      ("2 ≠ 1 should be visible: " ^ Weight.string_of_truth_failure e)

(* ============================================================
   T9: Design of ∀X X built from X ⅋ ヲ and ヲ
   (Wo §4.5.3, Second-order paper §3 fn. 8, D5)
   Passes the ∀ usine (X1=ヲ, X2=ヲ⊗ヲ, X3=ヲ⅋ヲ), invisible
   ============================================================ *)

let test_t9_forall_x_x_invisible () =
  (* D = ⟦C[x'·x], v[x·k]⟧ + ⟦w[x·k]⟧ where C is alethic and v,w are in
     the normative τ zone (%norm). *)
  let d_forall =
    [ star
        [ pfunc "c" [ cons (const "xp") (v "X") ]
        ; pfunc "v" [ norm (cons (const "k") (v "X")) ]
        ]
    ; star [ pfunc "w" [ norm (cons (const "k") (v "X")) ] ]
    ]
  in
  (* X1 = ヲ *)
  let g_x1 =
    [ star [ nfunc "c" [ cons (const "xp") (v "X") ]; func "%wo" [ v "X" ] ]
    ; star
        [ nfunc "v" [ norm (cons (const "k") (v "X")) ]
        ; nfunc "w" [ norm (cons (const "k") (v "X")) ]
        ]
    ]
  in
  (* X2 = ヲ ⊗ ヲ *)
  let g_x2 =
    [ star
        [ nfunc "c" [ cons (const "xp") (cons (const "g") (v "X")) ]
        ; nfunc "c" [ cons (const "xp") (cons (const "d") (v "X")) ]
        ; func "%wo" [ v "X" ]
        ]
    ; star
        [ nfunc "v" [ norm (cons (const "k") (cons (const "g") (v "X"))) ]
        ; nfunc "w" [ norm (cons (const "k") (cons (const "g") (v "X"))) ]
        ]
    ; star
        [ nfunc "v" [ norm (cons (const "k") (cons (const "d") (v "X"))) ]
        ; nfunc "w" [ norm (cons (const "k") (cons (const "d") (v "X"))) ]
        ]
    ]
  in
  (* X3 = ヲ ⅋ ヲ (two dogs, g and d) *)
  let g_x3_g =
    [ star
        [ nfunc "c" [ cons (const "xp") (cons (const "g") (v "X")) ]
        ; func "%wo" [ v "X" ]
        ]
    ; star
        [ nfunc "v" [ norm (cons (const "k") (cons (const "g") (v "X"))) ]
        ; nfunc "w" [ norm (cons (const "k") (cons (const "g") (v "X"))) ]
        ]
    ]
  in
  let g_x3_d =
    [ star
        [ nfunc "c" [ cons (const "xp") (cons (const "d") (v "X")) ]
        ; func "%wo" [ v "X" ]
        ]
    ; star
        [ nfunc "v" [ norm (cons (const "k") (cons (const "d") (v "X"))) ]
        ; nfunc "w" [ norm (cons (const "k") (cons (const "d") (v "X"))) ]
        ]
    ]
  in
  match Weight.check_invisible ~dogs:[ g_x1; g_x2; g_x3_g; g_x3_d ] d_forall with
  | Ok entries ->
    let weights = List.map entries ~f:(fun e -> e.weight) in
    Alcotest.(check (list int)) "∀X X gains" [ -1; -2; -1; -1 ] weights
  | Error e ->
    Alcotest.fail
      ("∀X X should pass ⊥ and be invisible: " ^ Weight.string_of_truth_failure e)

let () =
  Alcotest.run "Alethic weights and Girard oracles (T1–T9)"
    [ ( "weights"
      , [ Alcotest.test_case "T1: single star weights (Def. 18)" `Quick
            test_t1_single_star_weights
        ; Alcotest.test_case "T2: weight under cut (QCheck, Wo §3.2.6)" `Quick
            test_t2_weight_under_cut
        ; Alcotest.test_case "T3: Euler-Poincare (QCheck, Wo §3.2.3)" `Quick
            test_t3_euler_poincare
        ] )
    ; ( "girard-oracles"
      , [ Alcotest.test_case "T4: TS IV §3.3 multiplicatives" `Quick
            test_t4_ts4_multiplicatives
        ; Alcotest.test_case "T5: フ and ヲ visible" `Quick
            test_t5_fu_and_wo_visible
        ; Alcotest.test_case "T6: ⟦を'(x), ふ(x)⟧ invisible" `Quick
            test_t6_fu_wo_equivalence_invisible
        ; Alcotest.test_case "T7: 0 := !(フ⅋ヲ)⊗ヲ invisible" `Quick
            test_t7_zero_invisible
        ; Alcotest.test_case "T8: 2 ≠ 1 visible" `Quick
            test_t8_two_neq_one_visible
        ; Alcotest.test_case "T9: ∀X X invisible" `Quick
            test_t9_forall_x_x_invisible
        ] )
    ]
