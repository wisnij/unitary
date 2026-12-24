## MODIFIED Requirements

### Requirement: The policy discloses the app's actual data behaviour
The policy SHALL state truthfully that the app collects no personal data,
contains no analytics, advertising, or tracking, and stores all user data
locally on the device.  It SHALL describe the app's only outbound network
request — the unauthenticated exchange-rate fetch — and SHALL disclose that
this request necessarily exposes the requester's IP address to the API
operator even though no user identifier is sent.  It SHALL state when the app
makes this request automatically, that the automatic request is on by default,
and that the user can turn it off in Settings and still refresh rates
manually.  It SHALL note that the web build is served by a third-party host
that logs requests as any host does, distinguishing the hosted app from the
installed app.  It SHALL provide a contact address.

#### Scenario: Local-only storage is stated
- **WHEN** the policy is read
- **THEN** it states that settings, worksheet values, and history are stored only on the user's device

#### Scenario: The single network request is described
- **WHEN** the policy is read
- **THEN** it identifies the exchange-rate API as the only service the app contacts, and states that the request carries no user identifier

#### Scenario: IP exposure is disclosed rather than glossed
- **WHEN** the policy describes the exchange-rate request
- **THEN** it discloses that the request reveals the requester's IP address to the API operator

#### Scenario: Web hosting is distinguished from the installed app
- **WHEN** the policy is read
- **THEN** it notes that using the app in a browser involves a third-party host that logs requests, which does not apply to the installed app

#### Scenario: A contact route is provided
- **WHEN** the policy is read
- **THEN** it provides an address for privacy enquiries

#### Scenario: Control over the automatic request is described
- **WHEN** the policy describes the exchange-rate request
- **THEN** it states that the automatic request is on by default, that it can be turned off in Settings, and that the app then makes the request only when the user refreshes rates manually

#### Scenario: First launch is disclosed
- **WHEN** the policy describes the exchange-rate request
- **THEN** it states that a new installation makes the request the first time the app starts
