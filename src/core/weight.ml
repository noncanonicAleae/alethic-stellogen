open Base
open Constellation
open Constellation.StellarRays
open Constellation.Raw

type ray_class =
  | Alethic
  | Normative
[@@deriving eq]

let contains_norm (r : ray) : bool =
  exists_func (fun (_, name) -> String.equal name "%norm") r

let has_wo_head : ray -> bool = function
  | Func ((_, "%wo"), _) -> true
  | _ -> false

let classify_ray (r : ray) : ray_class =
  if has_wo_head r || contains_norm r then Normative else Alethic

let classify_star (s : Raw.star) : ray_class =
  if List.exists s.content ~f:(fun r -> equal_ray_class (classify_ray r) Normative)
  then Normative
  else Alethic

let star_weight (s : Raw.star) : int =
  if List.is_empty s.content then 0
  else
    let norm_count, alethic_count =
      List.fold s.content ~init:(0, 0) ~f:(fun (m, n) r ->
        match classify_ray r with
        | Normative -> (m + 1, n)
        | Alethic -> (m, n + 1) )
    in
    if norm_count = 0 then 2 - alethic_count else -alethic_count

let constellation_weight (c : Raw.constellation) : int =
  List.fold c ~init:0 ~f:(fun acc s -> acc + star_weight s)

let design_constellation (diag : Wo.diagram) : Raw.constellation =
  List.filter_map diag.vertices ~f:(fun v ->
    if Wo.equal_side v.side Wo.Design then
      Some { content = v.rays; bans = v.bans }
    else None )

let is_neutral_wo = function
  | Func ((Null, "%wo"), _) -> true
  | _ -> false

let pruned_gardien_constellation (diag : Wo.diagram) : Raw.constellation =
  List.filter_map diag.vertices ~f:(fun v ->
    if Wo.equal_side v.side Wo.Gardien then
      let rays = List.filter v.rays ~f:(fun r -> not (is_neutral_wo r)) in
      if List.is_empty rays then None else Some { content = rays; bans = v.bans }
    else None )

let gain (diag : Wo.diagram) : int =
  constellation_weight (design_constellation diag)

type gardien_kind =
  | Dog
  | Cerberus
[@@deriving eq]

let string_of_gardien_kind = function Dog -> "dog" | Cerberus -> "cerberus"

type entry =
  { gardien_kind : gardien_kind
  ; gardien_index : int
  ; switching : Wo.switching
  ; weight : int
  ; vertices : Wo.vertex list
  ; non_ground_tranches : ray list
  }

type truth_failure =
  | Orthogonality_failure of
      { gardien_kind : gardien_kind
      ; gardien_index : int
      ; failure : Wo.failure
      }
  | Negative_weight of entry
  | No_negative_weight

let check_gardien_list ~config ~kind ~cerberus design gardiens =
  List.foldi gardiens ~init:(Ok []) ~f:(fun idx acc gardien ->
    match acc with
    | Error _ as e -> e
    | Ok entries -> (
      match Wo.check_orthogonal ~config ~cerberus design gardien with
      | Error failure ->
        Error
          (Orthogonality_failure
             { gardien_kind = kind; gardien_index = idx; failure } )
      | Ok pairs ->
        let new_entries =
          List.map pairs ~f:(fun (switching, diag) ->
            { gardien_kind = kind
            ; gardien_index = idx
            ; switching
            ; weight = gain diag
            ; vertices = diag.vertices
            ; non_ground_tranches = diag.non_ground_tranches
            } )
        in
        Ok (entries @ new_entries) ) )

let check_usine ?(config = Wo.default_config) ~dogs ?(cerberi = [])
  (design : Raw.constellation) : (entry list, truth_failure) Result.t =
  match check_gardien_list ~config ~kind:Dog ~cerberus:false design dogs with
  | Error _ as e -> e
  | Ok dog_entries -> (
    match
      check_gardien_list ~config ~kind:Cerberus ~cerberus:true design cerberi
    with
    | Error _ as e -> e
    | Ok cerb_entries -> Ok (dog_entries @ cerb_entries) )

let check_visible ?(config = Wo.default_config) ~dogs ?(cerberi = [])
  (design : Raw.constellation) : (entry list, truth_failure) Result.t =
  match check_usine ~config ~dogs ~cerberi design with
  | Error _ as e -> e
  | Ok entries -> (
    match List.find entries ~f:(fun e -> e.weight < 0) with
    | Some neg -> Error (Negative_weight neg)
    | None -> Ok entries )

let check_invisible ?(config = Wo.default_config) ~dogs ?(cerberi = [])
  (design : Raw.constellation) : (entry list, truth_failure) Result.t =
  match check_usine ~config ~dogs ~cerberi design with
  | Error _ as e -> e
  | Ok entries ->
    if List.exists entries ~f:(fun e -> e.weight < 0) then Ok entries
    else Error No_negative_weight

let string_of_truth_failure = function
  | Orthogonality_failure { gardien_kind; gardien_index; failure } ->
    Printf.sprintf "%s #%d: %s"
      (string_of_gardien_kind gardien_kind)
      gardien_index
      (Wo.string_of_failure failure)
  | Negative_weight e ->
    Printf.sprintf "%s #%d [switching: %s]: negative_weight (%d)"
      (string_of_gardien_kind e.gardien_kind)
      e.gardien_index
      (Wo.string_of_switching e.switching)
      e.weight
  | No_negative_weight ->
    "no_negative_weight (every gardien and switching had weight >= 0)"
