(lang dune 3.7)

(name stellogen)

(generate_opam_files true)

(source
 (github noncanonicAleae/alethic-stellogen))

(authors "Boris Eng")

(maintainers "Boris Eng")

(license GPL-3.0-only)

(documentation https://github.com/noncanonicAleae/alethic-stellogen/blob/main/README.md)

(package
 (name stellogen)
 (synopsis "alethic-stellogen: a fork of Stellogen adding Wo-faithful normalisation and alethic weight semantics.")
 (depends base menhir sedlex ppx_deriving js_of_ocaml js_of_ocaml-ppx)
 (tags
  ("transcendental syntax" "logic programming" "constraint programming" "resolution logic" "unification" "self-assembly")))

(using menhir 2.1)

; See the complete stanza docs at https://dune.readthedocs.io/en/stable/dune-files.html#dune-project
