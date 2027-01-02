# CDAWG package format v1 (draft)

A .cdpkg file is a gzip-compressed POSIX tar archive containing manifest.txt and payload/.
The manifest uses UTF-8 key=value lines: format=1, name, version, architecture, license, depends.
Dependencies are comma-separated package names in v1; version constraints are reserved.
Names use lowercase ASCII letters, digits, dots, underscores and hyphens, starting with a letter or digit.
Payload paths are relative to the installation root. Reject traversal, absolute paths, duplicate entries, special files and links in v1.

Repository metadata must bind package name, version, architecture, size and SHA-256 digest to a trusted signature. Unknown keys and invalid signatures fail closed. No maintainer scripts in v1.

Database: /var/lib/cdpkg; cache: /var/cache/cdpkg; configuration: /etc/cdpkg/repos.d.
Transactions must check dependencies, reverse dependencies and file ownership conflicts before modifying files. Use a lock, staging and a recovery journal. Never overwrite unowned files. Test under an isolated root before enabling live installation.

Initial implementation milestones: manifest parser, package inspection, archive validation, local database, transactions, repository verification, dependency resolution and cross-compiled ISO integration.
Core authentication and installer work remains deferred; this branch is experimental.
