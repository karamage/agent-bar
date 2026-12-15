const scene = document.querySelector('.hero')
const cat = document.querySelector('.cat')
const pause = document.querySelector('#pause')
const options = document.querySelectorAll('[data-pose]')
const motion = matchMedia('(prefers-reduced-motion: reduce)')
const ja = document.documentElement.lang === 'ja'
function setPaused(paused) {
  scene.classList.toggle('paused', paused)
  document.documentElement.style.setProperty('--playback', paused ? 'paused' : 'running')
  pause.setAttribute('aria-label', paused ? (ja ? '再生' : 'Play animation') : (ja ? '一時停止' : 'Pause animation'))
}
setPaused(motion.matches)
motion.addEventListener('change', e => setPaused(e.matches))
pause.addEventListener('click', () => setPaused(!scene.classList.contains('paused')))
for (const option of options) {
  option.addEventListener('click', () => {
    for (const button of options) button.setAttribute('aria-pressed', String(option === button))
    scene.dataset.state = option.dataset.pose
  })
}
let petTimer
cat.addEventListener('click', () => {
  cat.classList.add('pet')
  clearTimeout(petTimer)
  petTimer = setTimeout(() => cat.classList.remove('pet'), 1050)
})
const theme = document.querySelector('#theme')
theme.addEventListener('click', () => {
  const night = theme.getAttribute('aria-pressed') !== 'true'
  theme.setAttribute('aria-pressed', String(night))
  const preview = document.querySelector('#preview')
  preview.src = night ? preview.dataset.night : preview.dataset.day
})
