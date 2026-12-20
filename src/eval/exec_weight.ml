open Base
open Constellation
open Constellation.StellarRays
open Constellation.Raw

type weighted_star =
  { star : Raw.star
  ; uses : Raw.star list
  ; weight : int
  }

type tracked_star =
  { t_star : Raw.star
  ; t_uses : Raw.star list
  }

let fmap_ban ~f = function
  | Ineq (b1, b2) -> Ineq (f b1, f b2)
  | Incomp (b1, b2) -> Incomp (f b1, f b2)

let rays_of_ban = function Ineq (b1, b2) | Incomp (b1, b2) -> [ b1; b2 ]

let map_raw_star ~f (s : Raw.star) : Raw.star =
  { content = List.map s.content ~f
  ; bans = List.map s.bans ~f:(fmap_ban ~f)
  }

let all_rays_of_tracked (ts : tracked_star) : ray list =
  let of_star s = s.content @ List.concat_map s.bans ~f:rays_of_ban in
  of_star ts.t_star @ List.concat_map ts.t_uses ~f:of_star

let coherent_bans bans =
  let inequalities, incompatibles =
    List.fold bans ~init:([], []) ~f:(fun (ineqs, incomps) ban ->
      match ban with
      | Ineq (b1, b2) -> ((b1, b2) :: ineqs, incomps)
      | Incomp (b1, b2) -> (ineqs, (b1, b2) :: incomps) )
  in
  let ineqs_ok =
    List.for_all inequalities ~f:(fun (b1, b2) -> not (equal_ray b1 b2))
  in
  let incomps_ok =
    let rec check = function
      | [] -> true
      | (box, slice) :: rest ->
        let conflict =
          List.exists rest ~f:(fun (b, s) ->
            equal_ray box b && not (equal_ray slice s) )
        in
        (not conflict) && check rest
    in
    check incompatibles
  in
  ineqs_ok && incomps_ok

let candidate_ray r = is_polarised r && ray_eligible r

let perform_fusion ~repl1 ~repl2 ~other_rays1 ~other_rays2 ~bans1 ~bans2 ~uses1
  ~uses2 ~theta : tracked_star =
  let rays1 = List.map other_rays1 ~f:repl1 in
  let rays2 = List.map other_rays2 ~f:repl2 in
  let nbans1 = List.map bans1 ~f:(fmap_ban ~f:repl1) in
  let nbans2 = List.map bans2 ~f:(fmap_ban ~f:repl2) in
  let nuses1 = List.map uses1 ~f:(map_raw_star ~f:repl1) in
  let nuses2 = List.map uses2 ~f:(map_raw_star ~f:repl2) in
  let apply_theta r = simplify_guards (subst theta r) in
  let t_star =
    { content = List.map (rays1 @ rays2) ~f:apply_theta
    ; bans = List.map (nbans1 @ nbans2) ~f:(fmap_ban ~f:(subst theta))
    }
  in
  let t_uses =
    List.map (nuses1 @ nuses2) ~f:(map_raw_star ~f:apply_theta)
  in
  { t_star; t_uses }

let try_internal_cut (ts : tracked_star) : tracked_star list option =
  let s = ts.t_star in
  let rays = Array.of_list s.content in
  let n = Array.length rays in
  let branch i j theta =
    let rest =
      Array.filter_mapi rays ~f:(fun k r ->
        if k = i || k = j then None else Some r )
      |> Array.to_list
    in
    let apply_theta r = simplify_guards (subst theta r) in
    let fused =
      { content = List.map rest ~f:apply_theta
      ; bans = List.map s.bans ~f:(fmap_ban ~f:(subst theta))
      }
    in
    if coherent_bans fused.bans then
      let t_uses = List.map ts.t_uses ~f:(map_raw_star ~f:apply_theta) in
      Some { t_star = fused; t_uses }
    else None
  in
  let rec try_ray i =
    if i >= n then None
    else if not (candidate_ray rays.(i)) then try_ray (i + 1)
    else
      let branches =
        List.range 0 n
        |> List.filter_map ~f:(fun j ->
          if j = i || not (candidate_ray rays.(j)) then None
          else
            match raymatcher rays.(i) rays.(j) with
            | None -> None
            | Some theta -> branch i j theta )
      in
      if List.is_empty branches then try_ray (i + 1) else Some branches
  in
  try_ray 0

let find_partner_matches ~repl1 ~repl2 (source_ray : ray) (partner : Raw.star) :
  (int * ray list * substitution) list =
  let rec scan idx before = function
    | [] -> []
    | r :: rest when not (candidate_ray r) -> scan (idx + 1) (r :: before) rest
    | r :: rest -> (
      match raymatcher (repl1 source_ray) (repl2 r) with
      | None -> scan (idx + 1) (r :: before) rest
      | Some theta ->
        let remaining = scan (idx + 1) (r :: before) rest in
        (idx, List.rev before @ rest, theta) :: remaining )
  in
  scan 0 [] partner.content

let find_ray_fusions ~var_counter ~source_idx ~source_ray ~other_source_rays
  ~source_bans ~source_uses ~(reactives : tracked_star array)
  ~(catalysts : Raw.star list) : tracked_star list * int list =
  let source_all_rays =
    (source_ray :: other_source_rays)
    @ List.concat_map source_bans ~f:rays_of_ban
    @ List.concat_map source_uses ~f:(fun u ->
      u.content @ List.concat_map u.bans ~f:rays_of_ban )
  in
  let repl1, used1 = injective_renaming !var_counter source_all_rays in
  let branches = ref [] in
  let consumed = ref [] in
  let try_partner (partner : tracked_star) : bool =
    let repl2, used2 =
      injective_renaming (!var_counter + used1) (all_rays_of_tracked partner)
    in
    let matches = find_partner_matches ~repl1 ~repl2 source_ray partner.t_star in
    let fused_any = ref false in
    List.iter matches ~f:(fun (_partner_ray_idx, other_partner_rays, theta) ->
      let fused =
        perform_fusion ~repl1 ~repl2 ~other_rays1:other_source_rays
          ~other_rays2:other_partner_rays ~bans1:source_bans
          ~bans2:partner.t_star.bans ~uses1:source_uses ~uses2:partner.t_uses
          ~theta
      in
      if coherent_bans fused.t_star.bans then (
        branches := fused :: !branches;
        fused_any := true;
        var_counter := !var_counter + used1 + used2 ) );
    !fused_any
  in
  Array.iteri reactives ~f:(fun i partner ->
    if i <> source_idx then if try_partner partner then consumed := i :: !consumed );
  List.iter catalysts ~f:(fun cat ->
    ignore (try_partner { t_star = cat; t_uses = [ cat ] } : bool) );
  (List.rev !branches, !consumed)

let exec_with_weights (mcs : Marked.constellation) : weighted_star list =
  let var_counter = ref 0 in
  let catalysts, seeded, plain =
    List.fold mcs ~init:([], [], []) ~f:(fun (cs, sds, pls) -> function
      | Marked.Catalyst s -> (s :: cs, sds, pls)
      | Marked.Seed s -> (cs, { t_star = s; t_uses = [ s ] } :: sds, pls)
      | Marked.Reactive s -> (cs, sds, { t_star = s; t_uses = [ s ] } :: pls) )
  in
  let catalysts = List.rev catalysts in
  let reactives = List.rev seeded @ List.rev plain in
  let try_internal reactives =
    let rec scan before = function
      | [] -> None
      | ts :: rest -> (
        match try_internal_cut ts with
        | Some branches -> Some (List.rev_append before (branches @ rest))
        | None -> scan (ts :: before) rest )
    in
    scan [] reactives
  in
  let try_external reactives =
    let arr = Array.of_list reactives in
    let n = Array.length arr in
    let rec per_star source_idx =
      if source_idx >= n then None
      else
        let ts = arr.(source_idx) in
        let rec per_ray before = function
          | [] -> None
          | r :: rest when not (candidate_ray r) -> per_ray (r :: before) rest
          | r :: rest ->
            let other = List.rev_append before rest in
            let branches, consumed_reactives =
              find_ray_fusions ~var_counter ~source_idx ~source_ray:r
                ~other_source_rays:other ~source_bans:ts.t_star.bans
                ~source_uses:ts.t_uses ~reactives:arr ~catalysts
            in
            if List.is_empty branches then per_ray (r :: before) rest
            else
              let kept =
                Array.filter_mapi arr ~f:(fun i s' ->
                  if
                    i = source_idx
                    || List.mem consumed_reactives i ~equal:Int.equal
                  then None
                  else Some s' )
                |> Array.to_list
              in
              Some (kept @ branches)
        in
        match per_ray [] ts.t_star.content with
        | Some result -> Some result
        | None -> per_star (source_idx + 1)
    in
    per_star 0
  in
  let rec loop reactives =
    let next =
      match try_internal reactives with
      | Some result -> Some result
      | None -> try_external reactives
    in
    match next with None -> reactives | Some result -> loop result
  in
  loop reactives
  |> List.filter_map ~f:(fun ts ->
    if List.is_empty ts.t_star.content then None
    else
      Some
        { star = ts.t_star
        ; uses = ts.t_uses
        ; weight = Weight.constellation_weight ts.t_uses
        } )
