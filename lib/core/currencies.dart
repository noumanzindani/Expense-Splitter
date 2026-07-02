/// A short list of common currencies for the group-creation picker. Amounts are
/// always stored in minor units, so any ISO-4217 code works — this is just the
/// convenient default set shown in the UI.
const List<String> kCommonCurrencies = [
  'USD',
  'EUR',
  'GBP',
  'INR',
  'JPY',
  'CAD',
  'AUD',
  'AED',
  'SGD',
  'CHF',
];

/// Default currency selected when creating a new group.
const String kDefaultCurrency = 'USD';
