import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["plate", "row", "icon"]
  static values = { stagger: { type: Number, default: 360 } }

  connect() {
    this.played = false

    const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    if (reduced || !("IntersectionObserver" in window)) {
      this.rowTargets.forEach((row) => row.classList.add("is-visible"))
      return
    }

    this.aim()
    this.onResize = () => { if (!this.played) this.aim() }
    window.addEventListener("resize", this.onResize)

    this.observer = new IntersectionObserver(
      (entries) => {
        if (!entries.some((entry) => entry.isIntersecting)) return
        this.observer.disconnect()
        this.play()
      },
      { threshold: 0.15, rootMargin: "0px 0px -10% 0px" }
    )
    this.observer.observe(this.element)
  }

  disconnect() {
    this.observer?.disconnect()
    window.removeEventListener("resize", this.onResize)
    this.timers?.forEach((timer) => clearTimeout(timer))
  }

  aim() {
    if (!this.hasPlateTarget) return

    const plate = this.plateTarget.getBoundingClientRect()
    const originX = plate.left + plate.width / 2
    const originY = plate.top + plate.height * 0.47

    this.iconTargets.forEach((icon, index) => {
      const box = icon.getBoundingClientRect()
      const spin = (index % 2 ? -1 : 1) * (160 + index * 40)
      icon.style.setProperty("--fall-x", `${Math.round(originX - (box.left + box.width / 2))}px`)
      icon.style.setProperty("--fall-y", `${Math.round(originY - (box.top + box.height / 2))}px`)
      icon.style.setProperty("--fall-spin", `${spin}deg`)
    })
  }

  play() {
    this.aim()
    this.played = true

    const rows = this.rowTargets
    const spin = rows.length * this.staggerValue + 1100
    this.element.style.setProperty("--recipe-plate-spin-duration", `${spin}ms`)
    this.element.classList.add("is-playing")

    this.timers = rows.map((row, index) =>
      setTimeout(() => row.classList.add("is-visible"), index * this.staggerValue)
    )
  }
}
