import { expect, test } from 'claude-code/testing'

import { tokenCount } from '../hooks/display/format'

test('a count that rounds up to ten thousand reads 10k, as every count from 10,000 does', () => {
  expect([999, 1000, 9949, 9950, 9999, 10_000].map(tokenCount)).toEqual(['999', '1.0k', '9.9k', '10k', '10k', '10k'])
})

test('a count that rounds up to a million reads 1.0M, never 1000k', () => {
  expect([999_499, 999_500, 999_999, 1_000_000, 1_250_000].map(tokenCount)).toEqual(['999k', '1.0M', '1.0M', '1.0M', '1.3M'])
})
