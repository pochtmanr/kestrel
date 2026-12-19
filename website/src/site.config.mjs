// The one place for facts that appear across the site and the legal pages.
// Legal pages and UI strings reference these as {{key}} tokens.
//
// Anything that still starts with "[TO ADD" is a placeholder, and the build fails on it:
// the text would otherwise be printed in the footer and the legal pages.

export const site = {
  url: 'https://kastrel.xyz',
  brand: 'Kastrel',
  appName: 'Kastrel Wallet',

  // Company (UK trading disclosures: these appear in the footer of every page).
  company: 'Simnetiq Ltd',
  registeredIn: 'England and Wales',
  companyNumber: '16861177',
  registeredOffice: '2 Frederick Street, Kings Cross, London, WC1X 0ND, United Kingdom',

  // Contact. One company mailbox for everything: kastrel.xyz has no mailboxes of its own.
  supportEmail: 'support@simnetiq.com',
  privacyEmail: 'support@simnetiq.com',
  securityEmail: 'support@simnetiq.com',

  // TestFlight or App Store link. While empty, the site shows "Coming soon" instead of a button.
  downloadUrl: '',

  // Shown in the privacy policy as the processor that serves this website.
  hostingProvider: 'Microsoft Azure',

  // Legal pages: bump when the text changes in substance.
  lastUpdated: { en: '28 November 2026', ru: '28 ноября 2026 г.', zh: '2026年11月28日' },

  // Facts quoted in copy. Keep in step with the app (FeeEstimate.typicalRange in FeeEstimate.swift).
  networkFee: '7–14 TRX',
  minAge: '18',
};

export const locales = [
  { code: 'en', path: '', lang: 'en', label: 'English', short: 'EN' },
  { code: 'ru', path: 'ru', lang: 'ru', label: 'Русский', short: 'RU' },
  { code: 'zh', path: 'zh', lang: 'zh-Hans', label: '简体中文', short: '中文' },
];

export const legalSlugs = ['privacy', 'terms', 'risks', 'restricted', 'legal', 'support', 'security'];
// Guides: same Markdown pipeline as the legal pages, but not legal documents.
export const guideSlugs = ['about', 'fees', 'help'];
export const pageSlugs = [...legalSlugs, ...guideSlugs];

export function placeholders() {
  return Object.entries(site)
    .filter(([, v]) => typeof v === 'string' && v.startsWith('[TO ADD'))
    .map(([k]) => k);
}
