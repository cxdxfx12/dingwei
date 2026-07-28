/**
 * 防抖函数
 * @param {function} fn - 需要防抖的函数
 * @param {number} delay - 延迟时间 (ms)
 * @returns {function} 防抖后的函数
 */
export default function debounce(fn, delay = 300) {
  let timer = null
  return function (...args) {
    if (timer) clearTimeout(timer)
    timer = setTimeout(() => {
      fn.apply(this, args)
      timer = null
    }, delay)
  }
}
