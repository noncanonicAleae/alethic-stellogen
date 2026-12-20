(** Alethic and normative classification, weight (Def. 18), gain (Def. 19),
    and truth/visibility relative to a finite usine (Def. 20).

    Follows Girard's Wo (§3.1.5, §3.2) and [alethic-stellogen-specification.md]. *)

open Constellation

type ray_class =
  | Alethic
  | Normative

val equal_ray_class : ray_class -> ray_class -> bool

(** Classify an instantiated ray (Wo §3.2.1):
    - [Normative] if its head symbol is [%wo] (any polarity) or its term
      contains [%norm] anywhere.
    - [Alethic] otherwise. *)
val classify_ray : ray -> ray_class

(** Classify a star: [Alethic] iff every ray in [s.content] is [Alethic];
    [Normative] if at least one ray is [Normative]. *)
val classify_star : Raw.star -> ray_class

(** Weight of a single star (Wo Def. 18):
    For a star with [m] normative rays and [n] alethic rays:
    - [2 - n] when [m = 0] (alethic star; [0] for an empty star)
    - [-n] when [m > 0] (normative star). *)
val star_weight : Raw.star -> int

(** Weight of a constellation (Wo Def. 18): sum of its star weights, equal to
    [2N - p] where [N] is the number of alethic stars and [p] the number of
    alethic rays. *)
val constellation_weight : Raw.constellation -> int

(** Extract the design-side constellation [D_E] from a Wo diagram (one
    instantiated star per design vertex). *)
val design_constellation : Wo.diagram -> Raw.constellation

(** Extract the pruned gardien-side constellation [E_D^-] from a Wo diagram
    (gardien vertices with the petiole's neutral [%wo] ray removed). *)
val pruned_gardien_constellation : Wo.diagram -> Raw.constellation

(** Gain [γ_E(D) := ϖ(D_E)] of a Wo diagram (Wo Def. 19). *)
val gain : Wo.diagram -> int

type gardien_kind =
  | Dog
  | Cerberus

val equal_gardien_kind : gardien_kind -> gardien_kind -> bool

val string_of_gardien_kind : gardien_kind -> string

(** One entry in a weight report: verdict/weight for one gardien and switching. *)
type entry =
  { gardien_kind : gardien_kind
  ; gardien_index : int
  ; switching : Wo.switching
  ; weight : int
  ; vertices : Wo.vertex list
  ; non_ground_tranches : ray list
  }

(** Failure reasons for [visible] / [invisible] assertions. *)
type truth_failure =
  | Orthogonality_failure of
      { gardien_kind : gardien_kind
      ; gardien_index : int
      ; failure : Wo.failure
      }
  | Negative_weight of entry
  | No_negative_weight

(** Evaluate a design against a finite usine [(dogs, cerberi)] and return the
    per-(gardien, switching) gain entries when orthogonality holds for every
    gardien and switching. *)
val check_usine :
  ?config:Wo.config ->
  dogs:Raw.constellation list ->
  ?cerberi:Raw.constellation list ->
  Raw.constellation ->
  (entry list, truth_failure) Result.t

(** Assert [(visible D Dogs Cerberi)]: orthogonality holds for every gardien
    and switching, and every gain is [>= 0] (Wo Def. 20, Q3). *)
val check_visible :
  ?config:Wo.config ->
  dogs:Raw.constellation list ->
  ?cerberi:Raw.constellation list ->
  Raw.constellation ->
  (entry list, truth_failure) Result.t

(** Assert [(invisible D Dogs Cerberi)]: orthogonality holds for every gardien
    and switching, and at least one (gardien, switching) has gain [< 0]. *)
val check_invisible :
  ?config:Wo.config ->
  dogs:Raw.constellation list ->
  ?cerberi:Raw.constellation list ->
  Raw.constellation ->
  (entry list, truth_failure) Result.t

(** Format a [truth_failure] for diagnostics. *)
val string_of_truth_failure : truth_failure -> string
