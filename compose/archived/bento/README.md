# BentoPDF

BentoPDF is a privacy-focused PDF toolkit that runs in your browser. It can merge, split, compress, convert, and edit PDF files, with the processing done on your own device rather than on a server.

> [!NOTE]
> This stack isn't deployed anymore. It's kept here for reference, and Renovate ignores `compose/archived`, so expect its images to be out of date.

## Services

| Service | Image                      | Port          |
| :------ | :------------------------- | :------------ |
| `app`   | `bentopdf/bentopdf-simple` | `9007` → 8080 |

## Configuration

- No environment variables are required for basic operation.

## Data and backups

- BentoPDF keeps no state, so there's no volume. Nothing here is backed up while the stack isn't deployed.

## Things to note

- The image uses the floating `latest` tag, pinned by digest.
