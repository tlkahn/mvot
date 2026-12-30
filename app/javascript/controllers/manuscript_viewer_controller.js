import { Controller } from "@hotwired/stimulus"

// OpenSeadragon sets a global: it is a classic script and not an ES module
const SCRIPT = "/openseadragon-4.1.1/openseadragon.min.js"
let library

function loadOpenSeadragon() {
  return library ||= new Promise((resolve, reject) => {
    const script = document.createElement("script")
    script.src = SCRIPT
    script.onload = resolve
    script.onerror = () => {
      library = null // The next viewer tries again
      reject(new Error(`${SCRIPT} did not load`))
    }
    document.head.append(script)
  })
}

// Shows either the pages that hold a verse, with the outlines of its lines (`pages`), or the tiles of one page with a
// spot that was placed by hand (`dziPath` and `marker`).
export default class extends Controller {
  static targets = ["viewer", "toggleBtn", "page", "previous", "next"]
  static values = {
    pages: Array,
    start: Number,
    dziPath: String,
    markerX: Number,
    markerY: Number
  }

  async connect() {
    this.markerVisible = true
    await loadOpenSeadragon()
    if (this.element.isConnected && !this.osd) this.initializeViewer()
  }

  initializeViewer() {
    this.osd = OpenSeadragon({
      element: this.viewerTarget,
      tileSources: this.hasPagesValue ? [] : this.dziPathValue,
      prefixUrl: "/openseadragon-4.1.1/images/",
      showNavigator: !this.hasPagesValue, // It would cover a part of the lines.
      navigatorPosition: "BOTTOM_RIGHT",
      showZoomControl: true,
      showHomeControl: true,
      showFullPageControl: false
    })

    this.osd.addHandler("open", () => {
      if (this.hasPagesValue) this.addOutlines()
      else this.addMarkerOverlay()
    })
    if (this.hasPagesValue) this.showPage(this.startValue)
  }

  choosePage({ params }) {
    this.showPage(params.index)
  }

  showPage(index) {
    this.page = this.pagesValue[index]
    this.pageTargets.forEach((button, i) => button.setAttribute("aria-pressed", i === index))
    this.osd.open({ type: "image", url: this.page.url })
    this.linkTo(this.previousTarget, "Previous", this.page.previous)
    this.linkTo(this.nextTarget, "Next", this.page.next)
  }

  // Blank and repeated pages are left out, so the next page is not always the next number
  linkTo(link, name, page) {
    link.hidden = !page
    if (!page) return

    link.href = page.url
    link.title = `${name} page: p. ${page.number}`
    link.setAttribute("aria-label", link.title)
  }

  // The outlines are in pixels of the image, so they turn and grow with it.
  addOutlines() {
    const image = this.osd.world.getItemAt(0)
    const { x: width, y: height } = image.getContentSize()
    const create = name => document.createElementNS("http://www.w3.org/2000/svg", name)

    this.marker = create("svg")
    this.marker.setAttribute("class", "line-outlines")
    this.marker.setAttribute("viewBox", `0 0 ${width} ${height}`)
    this.page.outlines.forEach(outline => {
      const polygon = create("polygon")
      polygon.setAttribute("points", outline.join(" "))
      this.marker.append(polygon)
    })
    this.showMarker()
    this.osd.addOverlay({ element: this.marker, location: image.imageToViewportRectangle(0, 0, width, height) })

    const points = this.page.outlines.flat()
    const [left, right] = [Math.min, Math.max].map(end => end(...points.map(([x]) => x)))
    const [top, bottom] = [Math.min, Math.max].map(end => end(...points.map(([, y]) => y)))
    const margin = (right - left) / 20
    this.osd.viewport.setRotation(this.page.rotation, true)
    this.osd.viewport.fitBounds(image.imageToViewportRectangle(
      left - margin, top - margin, right - left + 2 * margin, bottom - top + 2 * margin), true)
  }

  addMarkerOverlay() {
    if (!this.hasMarkerXValue || !this.hasMarkerYValue) return

    this.marker = document.createElement("div")
    this.marker.className = "variant-marker-overlay"

    // Convert pixel coordinates to viewport coordinates
    const viewportPoint = this.osd.viewport.imageToViewportCoordinates(
      this.markerXValue,
      this.markerYValue
    )

    this.osd.addOverlay({
      element: this.marker,
      location: viewportPoint,
      placement: OpenSeadragon.Placement.TOP_LEFT
    })
  }

  toggleMarker() {
    if (!this.marker) return

    this.markerVisible = !this.markerVisible
    this.showMarker()

    if (this.hasToggleBtnTarget) {
      this.toggleBtnTarget.textContent = this.markerVisible ? "Hide Marker" : "Show Marker"
    }
  }

  showMarker() {
    // OpenSeadragon sets `display` itself.
    this.marker.style.visibility = this.markerVisible ? "" : "hidden"
  }

  disconnect() {
    this.tearDown()
  }

  // Also before Turbo keeps a copy of the page: the viewer builds itself again
  tearDown() {
    this.osd?.destroy()
    this.osd = null
  }
}
