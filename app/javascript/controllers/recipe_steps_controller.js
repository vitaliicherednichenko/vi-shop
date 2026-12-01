import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["track", "card", "prev", "next"]
  static values = { throttle: { type: Number, default: 420 } }

  connect() {
    this.shown = 0
    this.lastStepAt = 0
    this.hijack = window.matchMedia("(hover: hover) and (pointer: fine)").matches &&
      !window.matchMedia("(prefers-reduced-motion: reduce)").matches

    this.onWheel = this.onWheel.bind(this)
    this.refresh = this.refresh.bind(this)

    if (this.hijack) {
      this.element.addEventListener("wheel", this.onWheel, { passive: false })
      this.observer = new IntersectionObserver((entries) => {
        if (entries.some((entry) => entry.isIntersecting) && this.shown === 0) this.reveal(1)
      }, { threshold: 0.25 })
      this.observer.observe(this.element)
    } else {
      this.reveal(this.cardTargets.length)
    }

    this.trackTarget.addEventListener("scroll", this.refresh, { passive: true })
    this.refresh()
  }

  disconnect() {
    this.element.removeEventListener("wheel", this.onWheel)
    this.trackTarget.removeEventListener("scroll", this.refresh)
    this.observer?.disconnect()
  }

  onWheel(event) {
    const forward = event.deltaY > 0
    const canAdvance = forward ? this.shown < this.cardTargets.length : this.shown > 1

    if (!canAdvance) return

    event.preventDefault()

    const now = Date.now()
    if (now - this.lastStepAt < this.throttleValue) return
    this.lastStepAt = now

    this.reveal(forward ? this.shown + 1 : this.shown - 1)
  }

  next() {
    this.reveal(Math.min(this.shown + 1, this.cardTargets.length))
  }

  previous() {
    this.reveal(Math.max(this.shown - 1, 1))
  }

  reveal(count) {
    this.shown = Math.max(0, Math.min(count, this.cardTargets.length))

    this.cardTargets.forEach((card, index) => {
      card.classList.toggle("is-visible", index < this.shown)
      card.setAttribute("aria-hidden", index < this.shown ? "false" : "true")
    })

    const current = this.cardTargets[this.shown - 1]
    if (current) {
      const gap = parseFloat(getComputedStyle(this.trackTarget).columnGap) || 0
      const offset = current.offsetLeft - this.trackTarget.offsetLeft
      const visibleWidth = this.trackTarget.clientWidth
      const target = Math.max(0, offset + current.offsetWidth + gap - visibleWidth)
      this.trackTarget.scrollTo({ left: target, behavior: "smooth" })
    }

    this.refresh()
  }

  refresh() {
    if (this.hasPrevTarget) this.prevTarget.disabled = this.shown <= 1
    if (this.hasNextTarget) this.nextTarget.disabled = this.shown >= this.cardTargets.length
  }
}
