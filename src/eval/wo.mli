(** Wo-faithful tree-diagram normaliser and orthogonality checker.

    Implements Girard's Wo (§2.1.2) normalisation:
    - Every star of D (design, positive) and G (gardien, negative + one neutral
      petiole ray [(%wo X)]) is reusable (copied with fresh variables per vertex).
    - Diagrams are trees rooted at G's petiole; internal cuts / loops are never
      formed.
    - Dead diagrams (an open coloured ray with no unifiable opposite-side
      partner) are discarded.
    - Search is bounded by max vertices per diagram ([bound]) and max search
      steps ([max_nodes]); exceeding either yields [Sn_not_established].
    - Closed components (saturated diagrams starting from a design star while
      avoiding the petiole) are detected and rejected as [Closed_component].
    - Slice bans [(slice (n T) k)] are checked after each extension and results
      are grouped per switching.
    - Provenance (every instantiated vertex and the final substitution) is
      preserved on each saturated diagram for alethic weight computation. *)

open Constellation
open Constellation.StellarRays

type side =
  | Design
  | Gardien

val equal_side : side -> side -> bool

(** One vertex in a Wo tree diagram: a freshly renamed copy of a star from
    either the design or the gardien, instantiated under the diagram's final
    substitution. *)
type vertex =
  { id : int
  ; side : side
  ; star_index : int
  ; rays : ray list
  ; bans : ban list
  }

(** A switching maps each canonicalised tranche (e.g. [(n T)]) to its chosen
    lamelle [k]. *)
type switching = (ray * ray) list

(** A saturated correct tree diagram rooted at G's petiole. *)
type diagram =
  { vertices : vertex list
  ; subst : substitution
  ; residue : Raw.star
  ; switching : switching
  ; non_ground_tranches : ray list
  }

(** Normalisation search bounds. *)
type config =
  { bound : int
  ; max_nodes : int
  }

val default_config : config

(** Failure reasons for Wo normalisation and orthogonality checks. *)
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

(** Saturated diagrams compatible with one switching. *)
type switching_result =
  { switching : switching
  ; diagrams : diagram list
  }

(** Full result of [normalise]. *)
type normalise_result =
  { all_diagrams : diagram list
  ; by_switching : switching_result list
  ; non_ground_tranches : ray list
  }

(** Apply Girard's exponential [!D]: every coloured ray [(L t)] of each star in
    [D] becomes [(L [Zd | t])] with [Zd] fresh per star. *)
val exponentiate : Raw.constellation -> Raw.constellation

(** Validate side polarities (all design rays positive, all gardien rays
    negative except exactly one neutral [%wo] petiole ray) and return the
    petiole star index in [gardien]. *)
val validate_sides :
  design:Raw.constellation ->
  gardien:Raw.constellation ->
  (int, failure) Result.t

(** Normalise [design] against [gardien] in Wo mode. *)
val normalise :
  ?config:config ->
  ?explicit_switching:switching ->
  Raw.constellation ->
  Raw.constellation ->
  (normalise_result, failure) Result.t

(** Check orthogonality [D ⊥ G] (or [!D ⊥ G] when [~cerberus:true]).
    Returns one [(switching, diagram)] pair per switching on success. *)
val check_orthogonal :
  ?config:config ->
  ?cerberus:bool ->
  ?explicit_switching:switching ->
  Raw.constellation ->
  Raw.constellation ->
  ((switching * diagram) list, failure) Result.t

(** Format a switching as a human-readable string. *)
val string_of_switching : switching -> string

(** Format a failure reason as a human-readable string. *)
val string_of_failure : failure -> string
