# Heliotrope
Code: [![CircleCI](https://dl.circleci.com/status-badge/img/gh/mlibrary/heliotrope/tree/master.svg?style=svg)](https://dl.circleci.com/status-badge/redirect/gh/mlibrary/heliotrope/tree/master)
[![Coverage Status](https://coveralls.io/repos/github/mlibrary/heliotrope/badge.svg?branch=master)](https://coveralls.io/github/mlibrary/heliotrope?branch=master)

Thanks to [Skylight](https://www.skylight.io/support/skylight-for-open-source): [![View performance data on Skylight](https://badges.skylight.io/status/TtaAmIlZOoFS.svg)](https://oss.skylight.io/app/applications/TtaAmIlZOoFS)

Jump In: [Issue Tracker](https://tools.lib.umich.edu/jira/projects/HELIO/issues)

# Table of Contents
* [What is Fulcrum? What is Heliotrope?](#what-is-fulcrum-what-is-heliotrope)
  * [Feature List](#feature-list)
* [Help/Contact](#helpcontact)
* [Getting started](#getting-started)
  * [Prerequisites](#prerequisites)
  * [Initial setup](#initial-setup)
* [Debugging](#debugging)
* [Testing](#testing)
* [License](#license)
* [Contributing](#contributing)
* [Ancillary Repositories](#ancillary-repositories)
* [Acknowledgements](#acknowledgements)

# What is Fulcrum? What is Heliotrope?
[Fulcrum](https://www.fulcrum.org) is an in-development publishing platform and set of hosting and publishing services aimed to help scholarly publishers present the full richness of their authors' research outputs in a durable, discoverable, and flexible form. Its first phase of development is focused on providing branded companion websites for books. Now, in its second phase, it will expand to host complete e-book collections, journals, and new forms of multimodal publications as well as provide a set of hosting and publishing services for publishers.

**Heliotrope** is the codebase behind the Fulcrum publishing platform. It is a Rails application that extends [Hyrax](https://github.com/samvera/hyrax)–the popular front-end repository solution from the [Samvera open source community](https://samvera.org/)–to provide solutions for scholarly publishers.

It is built by the [University of Michigan Library](https://www.lib.umich.edu) and managed by the Library's publishing division, [Michigan Publishing](https://www.publishing.umich.edu).

## Feature List
In addition to the [features that come with Hyrax](https://github.com/samvera/hyrax/wiki/Feature-matrix), Heliotrope offers the following:
* Web-based e-book reader for [FileSets](http://pcdm.org/works#FileSet) that are valid EPUBs. The e-book reader is delivered as a single-page JS application that is included with Heliotrope as a gem. [See the wiki for more details and features](https://github.com/mlibrary/heliotrope/wiki/EPUB-Reader) specific to the e-book reader. ([Example](https://hdl.handle.net/2027/fulcrum.t722h883s))
* Publisher catalog page listing [Works](http://pcdm.org/works#Work) associated with publisher ([Example](https://www.fulcrum.org/michigan)).
* Customized branding (logo, colors, fonts) for publisher that is applied to associated Works and FileSets ([Example](https://www.fulcrum.org/concern/monographs/w0892995q)).
* Publisher-specific usage analytics (eg, support for multiple Google Analytics IDs on a single page, allowing each publisher to have their own Google Analytics property).
* Bulk importer for Works and their children.
* Embed codes for FileSets, allowing FileSets to be embedded into external websites and EPUB files.
* Support for FileSets that are hosted externally  ([Example](https://www.fulcrum.org/concern/file_sets/zg64tk984)).
* Additional metadata fields for Books and their associated media.
* Accessibility improvements to meet Section 508 and [WCAG 2.0AA guidelines](https://www.w3.org/TR/WCAG20/).
* Delivery of time-based media through an accessible media player, [AblePlayer](https://ableplayer.github.io/ableplayer/). Support for transcripts and captions when provided ([Example](https://www.fulcrum.org/concern/file_sets/jh343s28d)).
* Delivery of [IIIF](http://iiif.io/)-served images using Leaflet ([Example](https://www.fulcrum.org/concern/file_sets/s7526c42w)).
* Integration with [Jekyll](https://jekyllrb.com/) static-site generator for "aboutware" static pages and blog.

# Help/Contact
For additional details and helpful hints [read our ever growing Wiki](https://github.com/mlibrary/heliotrope/wiki). To get in touch with us over e-mail, contact the [Fulcrum Developers List](mailto:fulcrum-dev@umich.edu).

# Getting started

## Prerequisites
  * Install and configure [Hyrax prerequisites](https://github.com/samvera/hyrax#prerequisites).
  * [Install redis](https://github.com/mlibrary/heliotrope/wiki/Background-Jobs#how-to-install-redis)
  * Install mysql ([Install MySQL OS X El Capitan](https://github.com/mlibrary/heliotrope/wiki/Install-MySQL-on-OS-X-El-Capitan))

## Initial setup
### 1. Getting a local copy, bundle install gems, and execute setup script

```
$ git clone https://github.com/mlibrary/heliotrope.git
$ cd heliotrope
$ bundle install
$ yarn install
$ bundle exec ./bin/setup
$ bundle exec rails checkpoint:migrate
$ bundle exec rake assets:precompile
```  
See the [Wiki](https://github.com/mlibrary/heliotrope/wiki/Static-Pages-and-Blog) for information on [Jekyll](https://jekyllrb.com/) integration.

### 2. Create users
#### Create fulcrum-system user
There is a rails task you execute to create a "fulcrum-system" user.
```
$ bundle exec rails system_user
```

If you need to run this when the app has been deployed, execute:
```
$ RAILS_ENV=production bundle exec rails system_user
```
#### Make yourself a "platform" admin
There is a rails task you can execute to create a "platform" admin user. It will prompt you for an email address and then create a user with the correct role.
```
$ bundle exec rails admin
```

If you need to run this when the app has been deployed, execute:
```
$ RAILS_ENV=production bundle exec rails admin
```

### 3. Run the application

Execute this command to start Fedora, Solr and Rails servers:
```
$ bundle exec rails hydra:server
```
Or, if you prefer to start each server individually execute each of the following commands in a seperate shells: *(you must use this alternate option if running on a VM)*

```
$ redis-server /usr/local/etc/redis.conf
$ fcrepo_wrapper -p 8984 --no-jms
$ solr_wrapper -p 8983 -d solr/config/ --collection_name hydra-development
$ bundle exec rails s
```
*NOTE:* You'll also want to make sure that you have MySQL started.

*NOTE:* There are also config files available for running the wrappers (which save you from having to remember ports, collection names etc). Their settings attempt to persist your Solr index as you move between dev and test. Use like so:
```
$ fcrepo_wrapper --config .wrap_conf/fcrepo_dev
$ solr_wrapper --config .wrap_conf/solr_dev
```

### 4. Create [default administrative set](https://github.com/samvera/hyrax#create-default-administrative-set)
```
$ bundle exec rails hyrax:default_admin_set:create
```

## Docker Setup for Development

Instead of running locally with solr_wrapper and fcrepo_wrapper, everything can be run with docker compose. The Docker setup uses entrypoints under `docker/entrypoints/`.
On startup, the app container will wait for dependencies, load the schema and seeds only if the development database is completely empty, and otherwise run `db:migrate`. It also runs `checkpoint:migrate`, `system_user`, and `jekyll:deploy` automatically. Initial setup does not reload the test database.

Use `bin/compose` for Docker Compose commands in this repo on both macOS and Linux.
- `bin/compose` automatically sets `DOCKER_DEFAULT_PLATFORM=linux/amd64` on macOS Apple Silicon unless you already set it.
- `bin/dc` remains available as a compatibility alias to `bin/compose`.

### 1. Create required config files (first time only)

`config/database.yml` and `config/secrets.yml` are not committed to the repo. Copy the samples before starting the stack:
```
cp config/database.yml.sample config/database.yml
cp config/secrets.yml.sample config/secrets.yml
```

### 2. Build and start services
```
bin/compose up -d --build
```

For EPUB search compatibility with legacy SQLite databases that use FTS4, configure Bundler before install:
```
bundle config build.sqlite3 "--with-sqlite-cflags=-DSQLITE_ENABLE_FTS3 -DSQLITE_ENABLE_FTS3_PARENTHESIS -DSQLITE_ENABLE_FTS4"
bundle config force_ruby_platform true
```

For Capistrano deployments, run the same `bundle config build.sqlite3 ...` command on the app release before `bundler:install` in your deploy project.

This starts the main development stack:
- `app` (Rails on `http://localhost:3000`)
- `resque`
- `db` (MariaDB)
- `solr`
- `fcrepo`
- `redis`

To rebuild the app image and install updated gems from `Gemfile.lock` without restarting its dependencies:
```
bin/compose up -d --build --no-deps app
```
The app entrypoint runs `bundle install` at startup. The database, Solr, Redis, and Fedora services must already be running.

To clear and rebuild precompiled assets in development:
```
bin/compose exec app bundle exec rails assets:clobber assets:precompile
```

#### Shared file storage

Both `app` and `resque` bind-mount the repository at `/app`. The development storage settings therefore already persist on the host and are shared between the web server and workers:

| Setting | Container path | Host path |
| --- | --- | --- |
| `scratch_space_path` | `/app/tmp` | `./tmp` |
| `derivatives_path` | `/app/tmp/derivatives` | `./tmp/derivatives` |
| `uploads_path` | `/app/tmp/uploads` | `./tmp/uploads` |
| `riiif_network_files_path` | `/app/tmp/network_files` | `./tmp/network_files` |

No separate `/fulcrum/data` mounts are needed with these defaults. If you override these settings in `config/settings/development.local.yml` to use paths outside `/app`, mount the same storage at those paths in both services and ensure it is writable by the container's `app` user. Preserve the trailing slash when specifying a custom `uploads_path`.

RIIIF downloads original images from Fedora into `riiif_network_files_path`. An error searching for `/app/tmp/<id>.{png,jpg,tif,tiff,jp2}` instead indicates that RIIIF is using its default filesystem resolver, not that the network cache needs a mount. Its HTTP resolver configuration must be applied through Rails' `to_prepare` callback so it survives development code reloads.

### 3. Create a platform admin (one time per database)
```
bin/compose exec app bundle exec rails admin
```

### 4. Create default administrative set (if needed)
```
bin/compose exec app bundle exec rails hyrax:default_admin_set:create
```

### 5. Running command line scripts on the host (optional)

If you need to run CLI scripts on your host machine (such as `script/import`, `script/export`, etc.) while your services run in Docker Compose, copy the sample environment file:
```
cp .env.example .env
```
This configures the host scripts to connect to the published ports and services (MariaDB, Solr, Fedora, Redis) exposed by Docker Compose. You can export these environment variables before running scripts:
```
set -a && source .env && set +a
script/import -d /path/to/assets -p press_subdomain -q
```

### 6. Stop services
```
bin/compose down
```

### Recovering from database startup failures

Stop the app and workers while investigating:
```
bin/compose stop app resque
bin/compose logs --tail=100 app
```

Older entrypoints ran `db:setup` on every start. That task replaces tables; a foreign-key error during schema loading can leave a partially rebuilt database and indexes whose migrations are still pending. The entrypoint now avoids reloading existing tables, and the uniqueness-index migration can resume when some of its unique indexes already exist.

After updating, retry startup with `bin/compose up -d --build`. If migrations still fail, inspect the actual SQL error rather than rerunning `db:setup` or disabling foreign-key checks. Back up the database before any manual repair. Tables replaced by an earlier schema load may already have lost data and foreign-key constraints; successful startup does not repair those losses, so restore a known-good backup if needed. Do not commit a schema dump generated from a partially rebuilt database. Do not use `bin/compose down -v` as a repair step: it deletes the stack's persistent volumes.


# Debugging
## Explain Partials
When running Rails server, set the `EXPLAIN_PARTIALS` environment variable to show partials being rendered in source html of your views. You can view this info using your browser's inspect element mode.

```
$ EXPLAIN_PARTIALS=true bundle exec rails s
```

*NOTE:* Because this feature can add a fair bit of overhead, it is restricted
to only run in development mode.

# Testing
To execute the continuous integration task run by CircleCI

```
$ bundle exec rails ci
```

## Starting servers individually when testing
Alternatively, you can start up each server individually.  This may be preferable because the ci task starts up and tears down Fedora and Solr before/after the test suite is run.

### 1. Start up FCrepo
```
$ fcrepo_wrapper -p 8986 --no-jms
```
or
```
$ fcrepo_wrapper --config .wrap_conf/fcrepo_test
```
### 2. Start up Solr
```
$ solr_wrapper -p 8985 -d solr/config/ --collection_name hydra-test
```
or
```
$ solr_wrapper --config .wrap_conf/solr_test
```
### 3. Run tests
```
$ bundle exec rails rubocop
$ bundle exec rails ruumba
$ bundle exec rails lib_spec
$ bundle exec rspec
```

### ERB Lint pilot

ERB Lint is an advisory check alongside Ruumba; it is not part of CI yet. To
try the selected rules without changing templates:

```
bundle exec ruby -rlogger -S erb_lint --lint-all --show-linter-names
```

In Docker, after installing the updated bundle, run:

```
bin/compose exec app bundle install
bin/compose exec app bundle exec ruby -rlogger -S erb_lint --lint-all --show-linter-names
```

The `-rlogger` option is needed for ERB Lint with Rails 6.1. The pilot checks
ERB spacing, comment syntax, HTML parser errors, and a small set of RuboCop
checks on individual ERB expressions. It includes the reader HTML templates,
but excludes `.js.erb` and `.text.erb` files because the HTML parser can
misinterpret their contents. Findings, including parser errors, need review;
the existing templates are not yet clean. Avoid autocorrection during the pilot.

## Running tests with Docker

Use the Docker Compose `test` profile for test Solr/Fedora and a dedicated `test` container.

### 1. Start test infrastructure
```
bin/compose --profile test up -d db redis solr-test fcrepo-test
```

### 2. Run the full test suite
```
bin/compose --profile test run --rm test
```

### 3. Run individual checks
```
bin/compose --profile test run --rm test bundle exec rspec spec/path/to_spec.rb
bin/compose --profile test run --rm test bundle exec rubocop
bin/compose --profile test run --rm test bundle exec rails ruumba
bin/compose --profile test run --rm test bundle exec rails lib_spec
```

### 4. Stop test infrastructure
```
bin/compose --profile test stop solr-test fcrepo-test
```

#### System specs
System specs may be skipped in CircleCI due to timing-related instability. This won't affect running `rspec` locally either directly or through the `ci` task. 


## Running specs individually
To run individual specs located in the `./lib/spec directory` (a.k.a lib_spec) first step into the lib directory and then execute rspec.
```
$ cd lib
$ bundle exec rspec
```

## Special note on running tests
As of June 20, 2017 there are tests that require the static pages to be built in order for routing to happen correctly (See [Static Pages and Blog](https://github.com/mlibrary/heliotrope/wiki/Static-Pages-and-Blog) documentation). This means you need to execute
```
$ bundle exec rails jekyll:deploy
```
before running rspec.  This only need be executed once. If you followed step 1 of the [initial setup](#initial-setup) then you did this already.

# License
Heliotrope is available under the [Apache 2.0 license](LICENSE.md).

# Contributing
We'd love to accept your contributions and there are lots of ways to engage with the Fulcrum project and Heliotrope codebase even if you aren't a developer. Please see our [contributing guidelines](https://github.com/mlibrary/heliotrope/wiki/How-to-Contribute) for how you can get involved.

Please note: As of May 14 2018, we have migrated our issues to a [JIRA project](https://tools.lib.umich.edu/jira/projects/HELIO/issues) and are no longer creating new issues in GitHub. All GitHub issues that were open at the time of migration will be updated with relevant links to the corresponding JIRA issue. If you find bugs or would like to open an issue, you can still use GitHub for that to open the conversation with Fulcrum developers.

# Ancillary Repositories

The Fulcrum Development Team have created a number of ancillary code repositories for handling different areas of business logic related to our use of the Heliotrope repository software. None of the libraries listed below are required in any way for the operation of Heliotrope and are tuned to the use cases and business logic relevant to the Fulcrum instance. They are offered here for possible adaptation and repurposing, or just to illustrate the cluster of tasks that necessarily arise around the operation of repository publishing software.

* [Heliotropium](https://github.com/mlibrary/heliotropium) is a collection of miscellaneous scripts that provide support and infrastructure for heliotrope in the Fulcrum production environment but don't require direct access to Hyrax data structures. Examples include task scheduling and fetching MARC records.
* [Winterberry](https://github.com/mlibrary/winterberry) provides a number of scripts for processing content in a production stream for eventual ingest into Heliotrope. 
* [Greensub](https://github.com/mlibrary/greensub) supports a number of business processes related to restricted repository content: assigning Monographs to specific restricted Products, and authorizing Institutions and Individuals to access those Products.
* [Turnsole](https://github.com/mlibrary/turnsole) provides the RESTful API for Greensub to communicate with Heliotrope.

# Acknowledgements
Initial development has been supported by a generous grant from the [Andrew W. Mellon Foundation](https://mellon.org/) and implemented by the University of Michigan Library and Press working with partners from Indiana, Minnesota, Northwestern, and Penn State universities and [Data Curation Experts](https://curationexperts.com/).

This project is tested with BrowserStack.
