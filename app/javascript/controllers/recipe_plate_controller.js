import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["plate", "row", "icon"]
  static values = { stagger: { type: Number, default: 360 } }

  connect() {
    this.timers = []

    const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    if (reduced || !("IntersectionObserver" in window)) {
      this.rowTargets.forEach((row) => row.classList.add("is-visible"))
      return
    }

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
    this.timers.forEach((timer) => clearTimeout(timer))
  }

  play() {
    const rows = this.rowTargets
    const spin = rows.length * this.staggerValue + 1100

    this.element.style.setProperty("--recipe-plate-spin-duration", `${spin}ms`)
    this.element.classList.add("is-playing")

    this.timers = rows.map((row, index) =>
      setTimeout(() => this.drop(row, index), index * this.staggerValue)
    )
  }

  drop(row, index) {
    if (!this.aim(index)) {
      row.classList.add("is-visible")
      return
    }

    requestAnimationFrame(() => requestAnimationFrame(() => row.classList.add("is-visible")))
  }

  aim(index) {
    if (!this.hasPlateTarget) return false

    const icon = this.iconTargets[index]
    if (!icon) return false

    const plate = this.plateTarget.getBoundingClientRect()
    const box = this.untransformedBox(icon)
    if (!plate.width || !box.width) return false

    const originX = plate.left + plate.width / 2
    const originY = plate.top + plate.height * 0.47
    const spin = (index % 2 ? -1 : 1) * (160 + index * 40)

    icon.style.setProperty("--fall-x", `${Math.round(originX - (box.left + box.width / 2))}px`)
    icon.style.setProperty("--fall-y", `${Math.round(originY - (box.top + box.height / 2))}px`)
    icon.style.setProperty("--fall-spin", `${spin}deg`)
    return true
  }

  untransformedBox(element) {
    const transform = element.style.transform
    const transition = element.style.transition

    element.style.transition = "none"
    element.style.transform = "none"
    const box = element.getBoundingClientRect()

    element.style.transform = transform
    void element.offsetWidth
    element.style.transition = transition

    return box
  }
}
