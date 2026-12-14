# USCIS tracker parsing attribution

Event names, descriptions and form-specific card names are adapted from https://github.com/uscis-tracker/uscis-tracker.github.io/blob/main/js/main.js (MIT, copyright 2026 uscis-tracker).

Source SHA-256: fa394029bbecc739d1239a71f6f260a79a5c7278ba94f5e06a6195d12e20f0dc. 64 dictionary entries plus the form-specific SA approval code are supported. Native stage/timeline/flag parsing follows that project, preserving raw fields. We do not infer an interview waiver, completion of every check, a decision deadline or officer review from absent events/flags.
