import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["item"]
  static values = { stagger: { type: Number, default: 90 } }

  connect() {
    if (!("IntersectionObserver" in window)) {
      this.itemTargets.forEach((item) => this.reveal(item))
      return
    }

    this.observer = new IntersectionObserver(
      (entries) => {
        entries
          .filter((entry) => entry.isIntersecting)
          .forEach((entry, index) => {
            setTimeout(() => this.reveal(entry.target), index * this.staggerValue)
            this.observer.unobserve(entry.target)
          })
      },
      { rootMargin: "0px 0px -12% 0px", threshold: 0.15 }
    )

    this.itemTargets.forEach((item) => this.observer.observe(item))
  }

  disconnect() {
    this.observer?.disconnect()
  }

  reveal(item) {
    const ring = item.querySelector("[data-recipe-ring]")
    if (ring) {
      const radius = ring.r.baseVal.value
      const circumference = 2 * Math.PI * radius
      const percentage = Math.min(Number(item.dataset.percentage || 0), 100)
      ring.style.strokeDasharray = `${circumference}`
      ring.style.strokeDashoffset = `${circumference - (circumference * percentage) / 100}`
    }

    item.classList.add("is-visible")
  }
}
