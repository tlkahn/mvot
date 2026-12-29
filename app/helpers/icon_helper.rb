module IconHelper
  # Line icons, drawn for mvot on a grid of 16 x 16
  ICONS = {
    document: "M3 1H10L13 4V15H3V1ZM10 1V4H13M5 8H11M5 10.5H11M5 13H8",
    edit: "M11 2L14 5L5 14H2V11L11 2Z",
    image: "M2 2H14A1 1 0 0 1 15 3V13A1 1 0 0 1 14 14H2A1 1 0 0 1 1 13V3A1 1 0 0 1 2 2ZM5 4.5A1.5 1.5 0 1 1 5 7.5A1.5 1.5 0 1 1 5 4.5M1 11L5 7L8 10L11 7L15 11",
    search: "M6.5 2A4.5 4.5 0 1 1 6.5 11A4.5 4.5 0 1 1 6.5 2M10 10L14 14"
  }.freeze

  def icon(name)
    tag.svg(tag.path(d: ICONS.fetch(name)), class: "icon", width: 16, height: 16, viewBox: "0 0 16 16", fill: "none",
            stroke: "currentColor", "stroke-width": 1.5, "stroke-linecap": "round", "stroke-linejoin": "round",
            aria: { hidden: true })
  end

  # A button that shows only an icon needs its name as a tooltip and for screen readers.
  def icon_label(text) = { title: text, aria: { label: text } }
end
