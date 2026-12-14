# Cross-platform data contracts

Design boundary for versioned public bulletin schemas, canonical fixtures and shared acceptance examples. The existing `design/mock/data/bulletins.json` is the selected upstream snapshot, not the final normalized CDN API.

Before production: define manifest/month/series JSON Schema; preserve `date`, `C`, `U` and missing as separate values; preserve historic raw identifiers; record source commit/hash, fetch time, verification time and USCIS filing-chart completeness. Add backward compatibility and invalid-payload fixtures. No client secret or account case data belongs in a public contract fixture.
