import { Controller } from "@hotwired/stimulus"

// OpenSeadragon is loaded via script tag as a global
// (it's a UMD library, not an ES module)

export default class extends Controller {
  static targets = ["modal", "viewer", "toggleBtn"]
  static values = {
    dziPath: String,
    markerX: Number,
    markerY: Number
  }

  connect() {
    this.osd = null
    this.marker = null
    this.markerVisible = true
    this.boundHandleKeydown = this.handleKeydown.bind(this)
  }

  open() {
    this.modalTarget.classList.add("ws-open")
    document.body.classList.add("modal-open")

    if (!this.osd) {
      this.initializeViewer()
    }

    document.addEventListener("keydown", this.boundHandleKeydown)
  }

  close() {
    this.modalTarget.classList.remove("ws-open")
    document.body.classList.remove("modal-open")
    document.removeEventListener("keydown", this.boundHandleKeydown)
  }

  initializeViewer() {
    this.osd = OpenSeadragon({
      element: this.viewerTarget,
      tileSources: this.dziPathValue,
      prefixUrl: "https://cdn.jsdelivr.net/npm/openseadragon@4.1/build/openseadragon/images/",
      showNavigator: true,
      navigatorPosition: "BOTTOM_RIGHT",
      showZoomControl: true,
      showHomeControl: true,
      showFullPageControl: false
    })

    this.osd.addHandler("open", () => {
      this.addMarkerOverlay()
    })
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
    this.marker.style.display = this.markerVisible ? "" : "none"

    if (this.hasToggleBtnTarget) {
      this.toggleBtnTarget.textContent = this.markerVisible ? "Hide Marker" : "Show Marker"
    }
  }

  handleKeydown(event) {
    if (event.key === "Escape") {
      this.close()
    }
  }

  backdropClick(event) {
    if (event.target.classList.contains("ws-modal-backdrop")) {
      this.close()
    }
  }

  disconnect() {
    if (this.osd) {
      this.osd.destroy()
      this.osd = null
    }
    document.removeEventListener("keydown", this.boundHandleKeydown)
  }
}
