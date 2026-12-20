open Base
open Constellation
open Constellation.StellarRays
open Constellation.Raw

type side =
  | Design
  | Gardien
[@@deriving eq]

type vertex =
  { id : int
  ; side : side
  ; star_index : int
  ; rays : ray list
  ; bans : ban list
  }

type switching = (ray * ray) list

type diagram =
  { vertices : vertex list
  ; subst : substitution
  ; residue : Raw.star
  ; switching : switching
  ; non_ground_tranches : ray list
  }

type config =
  { bound : int
  ; max_nodes : int
  }

let default_config = { bound = 70; max_nodes = 200_000 }

type failure =
  | Side_polarity of string
  | No_diagram of { switching : switching }
  | Two_diagrams of
      { switching : switching
      ; count : int
      }
  | Bad_residue of
      { switching : switching
      ; residue : Raw.star
      }
  | Closed_component of
      { star_index : int
      ; switching : switching
      ; vertices : vertex list
      }
  | Sn_not_established

type switching_result =
  { switching : switching
  ; diagrams : diagram list
  }

type normalise_result =
  { all_diagrams : diagram list
  ; by_switching : switching_result list
  ; non_ground_tranches : ray list
  }

(* ============================================================
   Helpers: Bans, Substitutions, Canonicalisation
   ============================================================ *)

let fmap_ban ~f = function
  | Ineq (b1, b2) -> Ineq (f b1, f b2)
  | Incomp (b1, b2) -> Incomp (f b1, f b2)

let rays_of_ban = function Ineq (b1, b2) | Incomp (b1, b2) -> [ b1; b2 ]

let all_star_rays (s : Raw.star) : ray list =
  s.content @ List.concat_map s.bans ~f:rays_of_ban

let compose_subst (delta : substitution) (theta : substitution) : substitution =
  let updated =
    List.map theta ~f:(fun (v, t) -> (v, subst delta t))
  in
  updated @ delta

(** Canonicalise variable names in a term so two terms are equal up to
    variable renaming iff their canonical forms are [equal_ray]. *)
let canonical_term (t : ray) : ray =
  let mapping : (StellarSig.idvar * ray) list ref = ref [] in
  let next_idx = ref 0 in
  let rec go = function
    | Var v -> (
      match List.Assoc.find !mapping ~equal:StellarSig.equal_idvar v with
      | Some canon -> canon
      | None ->
        let idx = !next_idx in
        Int.incr next_idx;
        let canon = Var ("_" ^ Int.to_string idx, None) in
        mapping := (v, canon) :: !mapping;
        canon )
    | Func (f, args) -> Func (f, List.map args ~f:go)
  in
  go t

(** Check ban coherence:
    - [Ineq (b1, b2)] fails when [b1] and [b2] are identical.
    - [Incomp (t1, k1)] and [Incomp (t2, k2)] fail when [t1] and [t2] are equal
      up to renaming (Q2) while [k1] and [k2] differ up to renaming. *)
let coherent_bans (bans : ban list) : bool =
  let ineqs, incomps =
    List.fold bans ~init:([], []) ~f:(fun (iq, ic) -> function
      | Ineq (b1, b2) -> ((b1, b2) :: iq, ic)
      | Incomp (t, k) -> (iq, (canonical_term t, canonical_term k) :: ic) )
  in
  let ineqs_ok =
    List.for_all ineqs ~f:(fun (b1, b2) -> not (equal_ray b1 b2))
  in
  let rec incomps_ok = function
    | [] -> true
    | (t1, k1) :: rest ->
      let conflict =
        List.exists rest ~f:(fun (t2, k2) ->
          equal_ray t1 t2 && not (equal_ray k1 k2) )
      in
      (not conflict) && incomps_ok rest
  in
  ineqs_ok && incomps_ok incomps

(** Extract deduplicated switching assignments and any non-ground tranches
    from a diagram's instantiated bans (Q2). *)
let extract_switching (bans : ban list) : switching * ray list =
  let add_unique_ray acc r =
    if List.mem acc r ~equal:equal_ray then acc else acc @ [ r ]
  in
  let sw, ng =
    List.fold bans ~init:([], []) ~f:(fun (sw, ng) -> function
      | Ineq _ -> (sw, ng)
      | Incomp (tranche, lamelle) ->
        let ng' = if is_ground tranche then ng else add_unique_ray ng tranche in
        let ct = canonical_term tranche in
        let ck = canonical_term lamelle in
        let sw' =
          if List.exists sw ~f:(fun (t, _) -> equal_ray t ct) then sw
          else sw @ [ (ct, ck) ]
        in
        (sw', ng') )
  in
  (sw, ng)

let switching_compatible ~(target : switching) (diagram_sw : switching) : bool =
  List.for_all diagram_sw ~f:(fun (t, k) ->
    match List.Assoc.find target ~equal:equal_ray t with
    | None -> true
    | Some k' -> equal_ray k k' )

(* ============================================================
   Side Polarity & Petiole Validation (D1)
   ============================================================ *)

let is_neutral_wo = function
  | Func ((Null, "%wo"), _) -> true
  | _ -> false

let is_pos_ray = function
  | Func ((Pos, _), _) -> true
  | _ -> false

let is_neg_ray = function
  | Func ((Neg, _), _) -> true
  | _ -> false

let validate_sides ~(design : Raw.constellation) ~(gardien : Raw.constellation)
  : (int, failure) Result.t =
  let check_design =
    List.find_mapi design ~f:(fun star_idx star ->
      List.find_mapi star.content ~f:(fun ray_idx r ->
        if is_pos_ray r then None
        else
          Some
            (Side_polarity
               (Printf.sprintf
                  "design star %d ray %d is not positive: %s"
                  star_idx ray_idx (Pretty.string_of_ray r) ) ) ) )
  in
  match check_design with
  | Some err -> Error err
  | None -> (
    let petiole_stars = ref [] in
    let bad_gardien =
      List.find_mapi gardien ~f:(fun star_idx star ->
        List.find_mapi star.content ~f:(fun ray_idx r ->
          if is_neg_ray r then None
          else if is_neutral_wo r then (
            petiole_stars := star_idx :: !petiole_stars;
            None )
          else
            Some
              (Side_polarity
                 (Printf.sprintf
                    "gardien star %d ray %d is neither negative nor neutral \
                     %%wo: %s"
                    star_idx ray_idx (Pretty.string_of_ray r) ) ) ) )
    in
    match bad_gardien with
    | Some err -> Error err
    | None -> (
      match !petiole_stars with
      | [ petiole_idx ] -> Ok petiole_idx
      | [] ->
        Error
          (Side_polarity
             "gardien has no neutral (%wo X) petiole ray" )
      | _ ->
        Error
          (Side_polarity
             "gardien has more than one neutral (%wo X) petiole ray" ) ) )

(* ============================================================
   Exponential !D (Cerberi)
   ============================================================ *)

let fresh_zd (used : StellarSig.idvar list) : StellarSig.idvar =
  let rec loop i =
    let candidate = ("Zd", Some i) in
    if List.mem used candidate ~equal:StellarSig.equal_idvar then loop (i + 1)
    else candidate
  in
  loop 0

let exponentiate_ray (zd : StellarSig.idvar) (r : ray) : ray =
  let cons_zd t = Func ((Null, "%cons"), [ Var zd; t ]) in
  match r with
  | Func (((Pos | Neg), _) as head, [ t ]) -> Func (head, [ cons_zd t ])
  | Func (((Pos | Neg), _) as head, []) ->
    Func (head, [ cons_zd (Func ((Null, "%nil"), [])) ])
  | Func (((Pos | Neg), _) as head, args) -> (
    match List.rev args with
    | last :: rev_init -> Func (head, List.rev (cons_zd last :: rev_init))
    | [] -> r )
  | other -> other

let exponentiate (design : Raw.constellation) : Raw.constellation =
  List.map design ~f:(fun star ->
    let used_vars = List.concat_map (all_star_rays star) ~f:vars in
    let zd = fresh_zd used_vars in
    { star with content = List.map star.content ~f:(exponentiate_ray zd) } )

(* ============================================================
   Tree-Diagram Search Engine
   ============================================================ *)

exception Bound_exceeded

type open_ray =
  { or_side : side
  ; or_ray : ray
  }

type raw_vertex =
  { id : int
  ; side : side
  ; star_index : int
  ; orig_rays : ray list
  ; orig_bans : ban list
  }

let opposite_side = function Design -> Gardien | Gardien -> Design

let same_locus_opposite_polarity (r1 : ray) (r2 : ray) : bool =
  match (r1, r2) with
  | Func ((p1, f1), _), Func ((p2, f2), _) ->
    String.equal f1 f2
    &&
    ( match (p1, p2) with
    | Pos, Neg | Neg, Pos -> true
    | _ -> false )
  | _ -> false

(** Instantiate a fresh renamed copy of [star] using [var_counter]. *)
let instantiate_star (var_counter : int ref) (star : Raw.star) :
  ray list * ban list =
  let repl, used = injective_renaming !var_counter (all_star_rays star) in
  var_counter := !var_counter + used;
  let rays = List.map star.content ~f:repl in
  let bans = List.map star.bans ~f:(fmap_ban ~f:repl) in
  (rays, bans)

let build_diagram (vertices_rev : raw_vertex list) (theta : substitution)
  (uncoloured : ray list) (bans : ban list) : diagram =
  let vertices =
    List.rev vertices_rev
    |> List.map ~f:(fun rv ->
      { id = rv.id
      ; side = rv.side
      ; star_index = rv.star_index
      ; rays = List.map rv.orig_rays ~f:(fun r -> simplify_guards (subst theta r))
      ; bans = List.map rv.orig_bans ~f:(fmap_ban ~f:(subst theta))
      } )
  in
  let residue = { content = uncoloured; bans } in
  let switching, non_ground_tranches = extract_switching bans in
  { vertices; subst = theta; residue; switching; non_ground_tranches }

(** Grow all correct saturated tree diagrams starting from [root_star] on
    [root_side]. When [stop_on_first] is true (used for closed-component
    detection), stops as soon as one saturated diagram is found. *)
let grow_trees ~(config : config) ~(nodes_visited : int ref)
  ~(var_counter : int ref) ~(design : Raw.star array)
  ~(gardien : Raw.star array) ~(exclude_petiole : int option)
  ~(stop_on_first : bool) ~(root_side : side) ~(root_star_index : int) :
  diagram list =
  let root_star =
    match root_side with
    | Design -> design.(root_star_index)
    | Gardien -> gardien.(root_star_index)
  in
  let root_rays, root_bans = instantiate_star var_counter root_star in
  if not (coherent_bans root_bans) then []
  else
    let root_vertex =
      { id = 0
      ; side = root_side
      ; star_index = root_star_index
      ; orig_rays = root_rays
      ; orig_bans = root_bans
      }
    in
    let open_rays, uncoloured =
      List.fold root_rays ~init:([], []) ~f:(fun (op, unc) r ->
        if is_polarised r then
          (op @ [ { or_side = root_side; or_ray = r } ], unc)
        else (op, unc @ [ r ]) )
    in
    let results = ref [] in
    let rec dfs ~vertex_count ~vertices_rev ~theta ~open_rays ~uncoloured ~bans
      =
      if stop_on_first && not (List.is_empty !results) then ()
      else (
        Int.incr nodes_visited;
        if !nodes_visited > config.max_nodes || vertex_count > config.bound then
          raise Bound_exceeded;
        match open_rays with
        | [] ->
          let diag = build_diagram vertices_rev theta uncoloured bans in
          results := diag :: !results
        | current :: rest_open ->
          let partner_side = opposite_side current.or_side in
          let candidates =
            match partner_side with Design -> design | Gardien -> gardien
          in
          Array.iteri candidates ~f:(fun cand_idx cand_star ->
            if stop_on_first && not (List.is_empty !results) then ()
            else
              let skip =
                match (partner_side, exclude_petiole) with
                | Gardien, Some pidx -> cand_idx = pidx
                | _ -> false
              in
              if not skip then
                let cand_rays, cand_bans =
                  instantiate_star var_counter cand_star
                in
                List.iteri cand_rays ~f:(fun ray_idx cand_ray ->
                  if stop_on_first && not (List.is_empty !results) then ()
                  else if same_locus_opposite_polarity current.or_ray cand_ray
                  then
                    match raymatcher current.or_ray cand_ray with
                    | None -> ()
                    | Some delta ->
                      let new_bans =
                        List.map (bans @ cand_bans)
                          ~f:(fmap_ban ~f:(subst delta))
                      in
                      if coherent_bans new_bans then (
                        let new_vid = vertex_count in
                        let new_vertex =
                          { id = new_vid
                          ; side = partner_side
                          ; star_index = cand_idx
                          ; orig_rays = cand_rays
                          ; orig_bans = cand_bans
                          }
                        in
                        let rest_open' =
                          List.map rest_open ~f:(fun o ->
                            { o with
                              or_ray = simplify_guards (subst delta o.or_ray)
                            } )
                        in
                        let uncoloured' =
                          List.map uncoloured ~f:(fun r ->
                            simplify_guards (subst delta r) )
                        in
                        let added_open, added_uncoloured =
                          List.foldi cand_rays ~init:([], [])
                            ~f:(fun idx (op, unc) r ->
                              if idx = ray_idx then (op, unc)
                              else
                                let r' = simplify_guards (subst delta r) in
                                if is_polarised r' then
                                  ( op
                                    @ [ { or_side = partner_side
                                        ; or_ray = r'
                                        }
                                      ]
                                  , unc )
                                else (op, unc @ [ r' ]) )
                        in
                        let theta' = compose_subst delta theta in
                        dfs ~vertex_count:(vertex_count + 1)
                          ~vertices_rev:(new_vertex :: vertices_rev)
                          ~theta:theta'
                          ~open_rays:(rest_open' @ added_open)
                          ~uncoloured:(uncoloured' @ added_uncoloured)
                          ~bans:new_bans ) ) ) )
    in
    dfs ~vertex_count:1 ~vertices_rev:[ root_vertex ] ~theta:[] ~open_rays
      ~uncoloured ~bans:root_bans;
    List.rev !results

(* ============================================================
   Switching Grouping (D2, Q2)
   ============================================================ *)

(** Collect all lamelles declared for each superposition head [(name, arity)]
    across all stars of [D] and [G]. *)
let declared_lamelles (stars : Raw.constellation) :
  ((string * int) * ray list) list =
  let table : ((string * int) * ray list) list ref = ref [] in
  let add key lamelle =
    let cl = canonical_term lamelle in
    let existing =
      List.Assoc.find !table
        ~equal:(fun (n1, a1) (n2, a2) -> String.equal n1 n2 && a1 = a2)
        key
      |> Option.value ~default:[]
    in
    if not (List.mem existing cl ~equal:equal_ray) then
      table :=
        List.Assoc.add !table
          ~equal:(fun (n1, a1) (n2, a2) -> String.equal n1 n2 && a1 = a2)
          key (existing @ [ cl ])
  in
  List.iter stars ~f:(fun s ->
    List.iter s.bans ~f:(function
      | Ineq _ -> ()
      | Incomp (Func ((_, name), args), lamelle) ->
        add (name, List.length args) lamelle
      | Incomp _ -> () ) );
  !table

let cartesian_switchings (tranche_domains : (ray * ray list) list) :
  switching list =
  let rec go = function
    | [] -> [ [] ]
    | (tranche, lamelles) :: rest ->
      let tails = go rest in
      List.concat_map lamelles ~f:(fun k ->
        List.map tails ~f:(fun tail -> (tranche, k) :: tail) )
  in
  go tranche_domains

let group_by_switching ~(declared : ((string * int) * ray list) list)
  ?(explicit_switching : switching option) (diagrams : diagram list) :
  switching_result list =
  match explicit_switching with
  | Some raw_sigma ->
    let sigma =
      List.map raw_sigma ~f:(fun (t, k) ->
        (canonical_term t, canonical_term k) )
    in
    let compat =
      List.filter diagrams ~f:(fun d ->
        switching_compatible ~target:sigma d.switching )
    in
    [ { switching = sigma; diagrams = compat } ]
  | None -> (
    let tranche_domains : (ray * ray list) list ref = ref [] in
    let add_tranche_lamelle t k =
      let existing =
        List.Assoc.find !tranche_domains ~equal:equal_ray t
        |> Option.value ~default:[]
      in
      let with_k =
        if List.mem existing k ~equal:equal_ray then existing
        else existing @ [ k ]
      in
      (* Also merge any lamelles declared for this superposition name in D/G *)
      let extra =
        match t with
        | Func ((_, name), args) ->
          List.Assoc.find declared
            ~equal:(fun (n1, a1) (n2, a2) -> String.equal n1 n2 && a1 = a2)
            (name, List.length args)
          |> Option.value ~default:[]
        | _ -> []
      in
      let merged =
        List.fold extra ~init:with_k ~f:(fun acc l ->
          if List.mem acc l ~equal:equal_ray then acc else acc @ [ l ] )
      in
      tranche_domains :=
        List.Assoc.add !tranche_domains ~equal:equal_ray t merged
    in
    List.iter diagrams ~f:(fun d ->
      List.iter d.switching ~f:(fun (t, k) -> add_tranche_lamelle t k) );
    match !tranche_domains with
    | [] -> [ { switching = []; diagrams } ]
    | domains ->
      let switchings = cartesian_switchings domains in
      List.map switchings ~f:(fun sigma ->
        let compat =
          List.filter diagrams ~f:(fun d ->
            switching_compatible ~target:sigma d.switching )
        in
        { switching = sigma; diagrams = compat } ) )

(* ============================================================
   Public Entry Points
   ============================================================ *)

let normalise ?(config = default_config) ?explicit_switching
  (design : Raw.constellation) (gardien : Raw.constellation) :
  (normalise_result, failure) Result.t =
  match validate_sides ~design ~gardien with
  | Error e -> Error e
  | Ok petiole_idx -> (
    let design_arr = Array.of_list design in
    let gardien_arr = Array.of_list gardien in
    let nodes_visited = ref 0 in
    let var_counter = ref 0 in
    try
      (* Step 2-5: Grow tree diagrams rooted at G's petiole *)
      let all_diagrams =
        grow_trees ~config ~nodes_visited ~var_counter ~design:design_arr
          ~gardien:gardien_arr ~exclude_petiole:None ~stop_on_first:false
          ~root_side:Gardien ~root_star_index:petiole_idx
      in
      (* Step 6: Look for closed components starting from each design star *)
      let closed =
        Array.find_mapi design_arr ~f:(fun star_idx _ ->
          match
            grow_trees ~config ~nodes_visited ~var_counter ~design:design_arr
              ~gardien:gardien_arr ~exclude_petiole:(Some petiole_idx)
              ~stop_on_first:true ~root_side:Design ~root_star_index:star_idx
          with
          | [] -> None
          | d :: _ ->
            Some
              (Closed_component
                 { star_index = star_idx
                 ; switching = d.switching
                 ; vertices = d.vertices
                 } ) )
      in
      match closed with
      | Some err -> Error err
      | None ->
        let declared = declared_lamelles (design @ gardien) in
        let by_switching =
          group_by_switching ~declared ?explicit_switching all_diagrams
        in
        let non_ground_tranches =
          List.fold all_diagrams ~init:[] ~f:(fun acc d ->
            List.fold d.non_ground_tranches ~init:acc ~f:(fun acc' t ->
              if List.mem acc' t ~equal:equal_ray then acc' else acc' @ [ t ] )
          )
        in
        Ok { all_diagrams; by_switching; non_ground_tranches }
    with Bound_exceeded -> Error Sn_not_established )

let is_wo_var_residue (residue : Raw.star) : bool =
  match residue.content with
  | [ Func ((Null, "%wo"), [ Var _ ]) ] -> true
  | _ -> false

let check_orthogonal ?(config = default_config) ?(cerberus = false)
  ?explicit_switching (design : Raw.constellation)
  (gardien : Raw.constellation) : ((switching * diagram) list, failure) Result.t
  =
  let design' = if cerberus then exponentiate design else design in
  match normalise ~config ?explicit_switching design' gardien with
  | Error e -> Error e
  | Ok { by_switching; _ } ->
    List.fold_result by_switching ~init:[] ~f:(fun acc { switching; diagrams } ->
      match diagrams with
      | [] -> Error (No_diagram { switching })
      | [ d ] ->
        if is_wo_var_residue d.residue then Ok ((switching, d) :: acc)
        else Error (Bad_residue { switching; residue = d.residue })
      | ds -> Error (Two_diagrams { switching; count = List.length ds }) )
    |> Result.map ~f:List.rev

(* ============================================================
   Formatting
   ============================================================ *)

let string_of_switching (sw : switching) : string =
  match sw with
  | [] -> "<default>"
  | pairs ->
    List.map pairs ~f:(fun (t, k) ->
      Printf.sprintf "%s=%s" (Pretty.string_of_ray t) (Pretty.string_of_ray k) )
    |> String.concat ~sep:", "

let string_of_failure = function
  | Side_polarity msg -> Printf.sprintf "side_polarity (%s)" msg
  | No_diagram { switching } ->
    Printf.sprintf "no_diagram [switching: %s]" (string_of_switching switching)
  | Two_diagrams { switching; count } ->
    Printf.sprintf "two_diagrams (%d diagrams) [switching: %s]" count
      (string_of_switching switching)
  | Bad_residue { switching; residue } ->
    Printf.sprintf "bad_residue (%s) [switching: %s]"
      (Pretty.string_of_star residue)
      (string_of_switching switching)
  | Closed_component { star_index; switching; _ } ->
    Printf.sprintf "closed_component (from design star %d) [switching: %s]"
      star_index
      (string_of_switching switching)
  | Sn_not_established -> "sn_not_established"
