import { Controller } from "@hotwired/stimulus"

const OPEN_ANGLE = -74
const TRIGGER = 0.68
const DOOR_SHUT = 0.85
const DOOR_OPEN = 0.22
const DOOR_INSET = 0.0333

export default class extends Controller {
  static targets = ["fridge", "door", "row", "icon"]

  connect() {
    const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    if (reduced || !this.hasFridgeTarget) {
      this.element.classList.add("is-open")
      this.rowTargets.forEach((row) => row.classList.add("is-visible"))
      return
    }

    this.layout()
    this.aimAll()

    this.onScroll = () => {
      if (this.frame) return
      this.frame = requestAnimationFrame(() => {
        this.frame = null
        this.update()
      })
    }

    this.onResize = () => {
      clearTimeout(this.resizeTimer)
      this.resizeTimer = setTimeout(() => {
        this.aimAll()
        this.update()
      }, 120)
    }

    window.addEventListener("scroll", this.onScroll, { passive: true })
    window.addEventListener("resize", this.onResize, { passive: true })
    this.update()

    document.fonts?.ready.then(() => this.onResize())
  }

  disconnect() {
    window.removeEventListener("scroll", this.onScroll)
    window.removeEventListener("resize", this.onResize)
    clearTimeout(this.resizeTimer)
    if (this.frame) cancelAnimationFrame(this.frame)
  }

  layout() {
    const count = this.rowTargets.length || 1

    this.seats = this.rowTargets.map((_row, index) => ({
      x: 0.5 + 0.26 * Math.sin(index * 2.399 + 1),
      y: 0.1 + ((index + 0.5) / count) * 0.56,
      tilt: ((index * 53) % 41) - 20
    }))
  }

  aimAll() {
    this.rowTargets.forEach((_row, index) => this.aim(index))
  }


  update() {
    const rows = this.rowTargets
    const height = window.innerHeight || document.documentElement.clientHeight
    const trigger = height * TRIGGER

    const tops = rows.map((row) => row.getBoundingClientRect().top)
    const cabinet = this.fridgeTarget.getBoundingClientRect()
    const doorTop = cabinet.top + cabinet.height * DOOR_INSET

    const shut = height * DOOR_SHUT
    const travel = height * (DOOR_SHUT - DOOR_OPEN)
    const progress = Math.min(1, Math.max(0, (shut - doorTop) / travel))
    const eased = 1 - Math.pow(1 - progress, 3)

    this.element.style.setProperty("--recipe-door-angle", `${(OPEN_ANGLE * eased).toFixed(1)}deg`)
    this.element.classList.toggle("is-open", progress > 0.2)
    rows.forEach((row, index) => row.classList.toggle("is-visible", tops[index] < trigger))
  }

  aim(index) {
    const icon = this.iconTargets[index]
    if (!icon) return false

    const origin = this.origin(index)
    if (!origin) return false

    const transition = icon.style.transition
    icon.style.transition = "none"
    icon.style.transform = "none"
    const box = icon.getBoundingClientRect()
    icon.style.transform = ""

    if (!box.width) {
      icon.style.transition = transition
      return false
    }

    icon.style.setProperty("--fall-x", `${Math.round(origin.x - (box.left + box.width / 2))}px`)
    icon.style.setProperty("--fall-y", `${Math.round(origin.y - (box.top + box.height / 2))}px`)
    icon.style.setProperty("--fall-spin", `${this.seats?.[index]?.tilt ?? 0}deg`)
    icon.style.setProperty("--fall-scale", "0.5")

    void icon.offsetWidth
    icon.style.transition = transition
    return true
  }

  origin(index) {
    const box = this.fridgeTarget.getBoundingClientRect()
    if (!box.width) return null

    const seat = this.seats?.[index] ?? { x: 0.5, y: 0.6 }
    return { x: box.left + box.width * seat.x, y: box.top + box.height * seat.y }
  }
}
