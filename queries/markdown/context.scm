; Replaces nvim-treesitter-context's markdown query (no `; extends`).
; Sections pin their heading. The part before the first heading is a section too, but without
; one: pinning it showed whatever line it started with (in a TODO note, the first task).
(section
  (atx_heading)) @context

(section
  (setext_heading)) @context

; A list item with nested items pins its own line while you're in them, so subtasks show their task
(list_item
  (list)) @context
