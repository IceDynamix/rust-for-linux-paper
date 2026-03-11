#let boxed(content) = [
  #box(
    width: 100%, 
    stroke: (left: 2pt + color.hsv(60deg, 100%, 100%)), 
    fill: color.hsv(60deg, 15%, 100%),
    inset: 5pt,
    content
  )
]

#let todo(t) = boxed[TODO: #t]