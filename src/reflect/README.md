# Header files in `reflect`

## External consumption only

### `MulleObjCBundleFoundation-export.h`

This file is generated for the Objective-C envelope header (typically
`MulleObjCBundleFoundation.h`). It contains the list of Objective-C headers that
are advertised to consumers of this library. See `mulle-sde files` for the
current header categorizations.


### `MulleObjCBundleFoundation-provide.h`

This file is generated for the Objective-C or C envelope header (typically
`MulleObjCBundleFoundation.h`). It contains the list of C headers that will be
advertised to consumers of this library. See `mulle-sde files` for the
current header categorizations.


### `objc-deps.inc`

This file contains Objective-C dependency information of this library.
It's updated during a build with [mulle-objc-tools](//github.com/mulle-objc/mulle-objc-tools).


## Internal and External consumption


### `MulleObjCBundleFoundation-import.h`

Objective-C dependency headers that this project uses are imported via
this file. Dependencies are managed with `mulle-sde dependency`
These dependencies are also available to consumers of this library.

Use `mulle-sde dependency add --objc --public <dependency>` to have the
respective `#import <dependency/dependency.h>` command show up.

These dependencies are also available to consumers of this library.


### `MulleObjCBundleFoundation-include.h`

C dependency and library headers that this project uses are imported via
this file. Dependencies are managed with `mulle-sde dependency`.
Libraries with `mulle-sde library`.
These dependencies are also available to consumers of this library.

Use `mulle-sde dependency add --c --public <dependency>` to have the
respective `#include <dependency/dependency.h>` command show up.

These dependencies are also available to consumers of this library.


## Internal consumption only


### `MulleObjCBundleFoundation-import-private.h`

Objective-C dependency headers that this project uses privately are imported
via this file.

Use `mulle-sde dependency add --objc --private <dependency>` to have the
respective `#import <dependency/dependency.h>` command show up.


### `MulleObjCBundleFoundation-include-private.h`

C dependency and library headers that this project uses privately are imported
via this file.

Use `mulle-sde dependency add --c --private <dependency>` to have the
respective `#include <dependency/dependency.h>` command show up.
