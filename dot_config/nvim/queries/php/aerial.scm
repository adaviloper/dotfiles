;; extends

; Local variable assignments (`$foo = 'bar';`). `function () {}` closures are
; skipped because aerial's base query already captures them as functions
; (it does not capture `fn () =>` arrow functions, so those stay).
(expression_statement
  (assignment_expression
    left: (variable_name) @name
    right: (_) @_value)
  (#not-kind-eq? @_value "anonymous_function")
  (#set! "kind" "Variable")) @symbol

; Class properties (`protected static ?string $model`), which the LSP backend
; normally provides
(property_declaration
  (property_element
    name: (variable_name) @name)
  (#set! "kind" "Property")) @symbol
