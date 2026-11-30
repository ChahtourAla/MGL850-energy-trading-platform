# Compatibility and historical evidence

The repository uses technical filenames for active modules and regression utilities. Superseded milestone-specific release notes and fixed-date execution entry points were retired from the current tree; their original contents remain available in Git history at commit `00e1f59` (or the corresponding uploaded baseline). Existing regression tests and the separate escrow implementation remain available.

The following compatibility identifiers are intentionally not renamed or rewritten:

- Applied Prisma migration directory names and SQL contents, database tables, columns, roles, functions, constraints and generated Prisma model names. Never edit applied migrations just to improve naming.
- Production Solidity sources and deployment journals, ABI and EIP-712 identities, pricing policy IDs, canonical hash domains, and plan version strings.
- Existing local review and audit artifact filenames, format markers, locking paths, and transaction journal values. A change to these can invalidate the approved digest or permit unsafe payment replay.
- Existing configuration/environment names and API response fields that are consumed by already configured processes. `BACKEND_API_URL` is preferred for the frontend, and `DAILY_MAX_GAS_HBAR` is preferred for the daily worker; older names still work. Other legacy keys remain valid.
- Historical tests, database provisioning utilities, and their fixture/state values. Some describe historical milestones in messages and assertions.

These identifiers are compatibility data, not recommended naming conventions for new code. Retiring them requires explicit schema/protocol migration and regression checks, not a global string replacement.

## Safety boundaries

No existing local database, wallet, secret, snapshot, signed transaction, or receipt is removed by the source cleanup. The historical payment date remains protected. The same allocation and review digests must be reproduced after a code rename. The offline checks do not substitute for a read-only live receipt audit and dashboard inspection. Do not redeploy contracts or rerun completed payments merely to validate source cleanup.
