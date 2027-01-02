/* t124: asm statements with FP operands beside many live values.  Whole numbers only. */
#ifdef __m68k__
#define TRUNC(y,x) __asm__ ("fintrz.x %1,%0" : "=f" (y) : "f" (x))
#define USE20 __asm__ volatile ("fload.d #0x3ff0000000000000,%%fp20" : : : "fp20")
#else
#define TRUNC(y,x) ((y) = (double) (long long) (x))
#define USE20
#endif
static inline double tr (double x) { double y; TRUNC (y, x); return y; }
__attribute__ ((noinline)) double ag (double x) { __asm__ volatile (""); return x + 1; }
__attribute__ ((noinline)) double a1 (double x) { return tr (x) + 1; }
__attribute__ ((noinline)) double a2 (double x) { USE20; return tr (x) + ag (x); }

/* Many values over a loop with calls, and asm before, in and after it.  */
__attribute__ ((noinline)) double a3 (const double *p, int n)
{
  double a = p[0], b = p[1], c = p[2], d = p[3], e = p[4], f = p[5], g = p[6], h = p[7];
  double i = p[8], j = p[9], k = p[10], l = p[11], s = tr (a);
  int q;
  for (q = 0; q < n; q++)
    {
      s += a + 2 * b; s -= c + d; s += ag (e); s += f - g; s += h + i; s -= j; s += k + l;
      if (q & 1)
	s += tr (s - a);
      a += b; b += c; c -= d; d += e; e -= f; f += g; g -= h; h += i; i -= j; j += k; k -= l; l += 1;
      if (s > 100000 || s < -100000)
	s = ag (q);
    }
  return tr (s) + a + b + c + d + e + f + g + h + i + j + k + l;
}

/* The asm only on one path; the other path has the register pressure.  */
__attribute__ ((noinline)) double a4 (const double *p, int n)
{
  double v[12], s = 0;
  int q;
  if (n < 0)
    return tr (p[0]);
  for (q = 0; q < 12; q++)
    v[q] = p[q] + n;
  for (q = 0; q < n; q++)
    s += v[0] * 2 + v[1] * 3 - v[2] + v[3] * 4 - v[4] + v[5] + v[6] - v[7] + v[8] * 2 - v[9] + v[10] - v[11] + ag (q);
  return s;
}

unsigned t124 (void)
{
  static const double p[12] = { 3, 1, 4, 1, 5, 9, 2, 6, 5, 3, 5, 8 };
  unsigned r = 7;
  int n;
  for (n = -1; n < 20; n++)
    {
      r = r * 31 + (unsigned) (int) a1 (n * 5);
      r = r * 31 + (unsigned) (int) a2 (n * 3);
      r = r * 31 + (unsigned) (int) a3 (p, n);
      r = r * 31 + (unsigned) (int) a4 (p, n);
    }
  return r;
}
