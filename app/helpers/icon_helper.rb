module IconHelper
  # Line icons, drawn for mvot on a grid of 16 x 16
  ICONS = {
    appearance: "M8 1.5A6.5 6.5 0 1 1 8 14.5A6.5 6.5 0 1 1 8 1.5M8 1.5V14.5M8 5L11.5 3.5M8 8H14.5M8 11L12 12.5",
    book: "M8 3.5C6.5 2.4 4.3 2 1.5 2V12.5C4.3 12.5 6.5 12.9 8 14C9.5 12.9 11.7 12.5 14.5 12.5V2C11.7 2 9.5 2.4 8 3.5V14",
    check: "M3 8.5L6.5 12L13 4.5",
    chevron_down: "M4 6L8 10L12 6",
    chevron_left: "M10 3L5 8L10 13",
    chevron_right: "M6 3L11 8L6 13",
    close: "M4 4L12 12M12 4L4 12",
    copy: "M5.5 5.5H14V14H5.5ZM3.5 10.5H2V2H10.5V3.5",
    decompose: "M8 5V8M2.75 11V8H13.25V11M8 8V11M6 1.5H10V5H6ZM1 11H4.5V14.5H1ZM6.25 11H9.75V14.5H6.25ZM11.5 11H15V14.5H11.5Z",
    diff: "M8 2V8M5 5H11M5 13H11",
    document: "M3 1H10L13 4V15H3V1ZM10 1V4H13M5 8H11M5 10.5H11M5 13H8",
    edit: "M11 2L14 5L5 14H2V11L11 2Z",
    expand: "M9.5 2H14V6.5M14 2L9.5 6.5M6.5 14H2V9.5M2 14L6.5 9.5",
    eye: "M1 8C3 4.7 5.3 3 8 3S13 4.7 15 8C13 11.3 10.7 13 8 13S3 11.3 1 8M8 5.75A2.25 2.25 0 1 1 8 10.25A2.25 2.25 0 1 1 8 5.75",
    form: "M7.5 3H2V14H13V8.5M12 1.5L14.5 4L8.5 10H6V7.5Z",
    gear: "M8 5.75A2.25 2.25 0 1 1 8 10.25A2.25 2.25 0 1 1 8 5.75M6.9 1.5H9.1L9.5 3.4L11.1 4.3L13 3.7L14.1 5.6L12.6 6.9V9.1L14.1 10.4L13 12.3L11.1 11.7L9.5 12.6L9.1 14.5H6.9L6.5 12.6L4.9 11.7L3 12.3L1.9 10.4L3.4 9.1V6.9L1.9 5.6L3 3.7L4.9 4.3L6.5 3.4Z",
    history: "M2.5 4.5A6.3 6.3 0 1 1 1.7 8M2.2 1.8V4.8H5.2M8 4.5V8L10.5 9.5",
    image: "M2 2H14A1 1 0 0 1 15 3V13A1 1 0 0 1 14 14H2A1 1 0 0 1 1 13V3A1 1 0 0 1 2 2ZM5 4.5A1.5 1.5 0 1 1 5 7.5A1.5 1.5 0 1 1 5 4.5M1 11L5 7L8 10L11 7L15 11",
    info: "M8 1.5A6.5 6.5 0 1 1 8 14.5A6.5 6.5 0 1 1 8 1.5M8 7.25V11.25M8 4.75V5",
    moon: "M13.5 9.75A6 6 0 1 1 6.25 2.5A4.75 4.75 0 0 0 13.5 9.75Z",
    note: "M2 2.5H14V11.5H8L4.5 14.5V11.5H2ZM5 5.5H11M5 8.5H9",
    plus: "M8 3V13M3 8H13",
    refresh: "M13.4 6A5.75 5.75 0 1 0 13.75 8M13.75 2.5V6H10.25",
    restore: "M5.5 2.5L2.5 5.5L5.5 8.5M2.5 5.5H9.5A4 4 0 0 1 9.5 13.5H6",
    search: "M6.5 2A4.5 4.5 0 1 1 6.5 11A4.5 4.5 0 1 1 6.5 2M10 10L14 14",
    sun: "M8 5A3 3 0 1 1 8 11A3 3 0 1 1 8 5M8 1V2.5M8 13.5V15M1 8H2.5M13.5 8H15M3.05 3.05L4.1 4.1M11.9 11.9L12.95 12.95M3.05 12.95L4.1 11.9M11.9 4.1L12.95 3.05",
    top: "M3 2H13M8 14V5.5M4 9L8 5L12 9",
    translate: "M1.5 3H8.5M5 1.5V3M7 3C6.3 6 4 8.3 1.5 9.5M3 3C3.8 5.8 5.5 8 8 9M7.5 14.5L11 6.5L14.5 14.5M8.7 12H13.3",
    trash: "M2 4H14M6 4V2H10V4M3.5 4L4.25 14H11.75L12.5 4M6.5 6.75V11.25M9.5 6.75V11.25"
  }.freeze

  def icon(name)
    tag.svg(tag.path(d: ICONS.fetch(name)), class: "icon", width: 16, height: 16, viewBox: "0 0 16 16", fill: "none",
            stroke: "currentColor", "stroke-width": 1.5, "stroke-linecap": "round", "stroke-linejoin": "round",
            aria: { hidden: true })
  end

  # A button that shows only an icon needs its name as a tooltip and for screen readers.
  def icon_label(text) = { title: text, aria: { label: text } }
end
