(** Provenance-tracking variant of upstream [Executor.exec] for
    [(exec-weight e ...)].

    Runs the exact same fusion rules as [Executor.exec] (leaving
    [src/eval/executor.ml] untouched) while tracking every star use (each
    reactive star or copy of a catalyst, instantiated as execution leaves it)
    that contributed to each result star, and computes its alethic weight. *)

open Constellation

type weighted_star =
  { star : Raw.star
  ; uses : Raw.star list
  ; weight : int
  }

(** Execute a marked constellation and return each non-empty result star
    together with the instantiated star uses that produced it and their total
    alethic weight. *)
val exec_with_weights : Marked.constellation -> weighted_star list
