# MulleObjCBundleFoundation Library Documentation for AI
<!-- Keywords: bundle, resource, dlopen, zip, embedded, mmap, objc -->
## 1. Introduction & Purpose

- MulleObjCBundleFoundation provides **`MulleBundle`**, a stripped down,
  string free bundle that finds resources, loads and unloads shared libraries,
  and reads assets straight out of a zip archive embedded in the executable.
- It solves the "where are my files and how do I dlopen them" problem for
  mulle-objc programs without dragging in `NSString`, `NSArray` or
  `NSDictionary`. It deliberately uses only `char *` (UTF-8) so it stays usable
  in game development and other size sensitive contexts.
- Key features: resource location with a POSIX-style layout, `dlopen`/`dlclose`
  wrapper, symbol lookup, a minimal dependency-free zip reader (STORED entries
  only, mmap backed), and support for a zip payload appended to the running
  executable.
- Relationship: it is an Objective-C foundation component. Its only declared
  mulle-sde dependency is `MulleObjC`; the zip reader additionally uses
  `mulle-mmap` (provided transitively). It does not depend on the rest of the
  `MulleFoundation` framework.

## 2. Key Concepts & Design Philosophy

- **String free by design.** All string parameters and results are UTF-8 C
  strings (`char *`). Accessors carry the `UTF8String` suffix (for example
  `pathUTF8String`) so this API can later be glommed onto `NSBundle` via a
  category or subclass without clashing with its `NSString` accessors.
- **Platform categories, optional methods.** The portable core in
  `MulleBundle.m` forwards to platform methods that are declared `@optional`
  and implemented in categories: `MulleBundle( Posix)`, `MulleBundle( Linux)`,
  `MulleBundle( Darwin)`. The core tests `respondsToSelector:` before forwarding,
  so a missing platform implementation degrades gracefully instead of crashing.
- **Ownership conventions.** `char *` accessors such as `pathUTF8String` return
  owned (malloc'd) ivar copies; setters copy their argument. Factory and
  path-building helpers return **autoreleased** strings that are valid until the
  current autorelease pool drains and must not be freed.
- **Resource layout (POSIX).** For an executable at `<root>/bin/<exe>` the
  resource path is `<root>/share/<name>`, where `<name>` is the executable's
  basename with its extension stripped and a leading `lib` removed (so
  `<root>/lib/libdemo.so` maps to `<root>/share/demo`). A non-executable path
  (e.g. a plain directory) falls back to the path itself.
- **Zip archives.** A minimal zip reader serves **only STORED (uncompressed)**
  entries. Archives are mmap'd read-only (from a file, an open file descriptor,
  a caller-owned byte range, or a payload appended to a file/executable).
  Returned entry pointers point into the mapping and stay valid while the
  archive is open.
- **Embedded bundles.** `+embeddedBundle` maps a zip appended after the last
  End-Of-Central-Directory record of the main executable, so assets can be
  shipped in a single file.

## 3. Core API & Data Structures

### 3.1. `MulleBundle.h`

The main Objective-C class. It is a subclass of `MulleObject`. The umbrella
header `MulleObjCBundleFoundation.h` imports this header.

#### `@interface MulleBundle : MulleObject`

Declared ivars (do not access directly):

```objc
@interface MulleBundle : MulleObject
{
   char    *_pathUTF8String;            // bundle root directory
   char    *_executablePathUTF8String;  // full path to exe or shared library

   void    *_handle;                    // dlopen handle
   void    *_startAddress;              // load address range, if known
   void    *_endAddress;

   void    *_zipArchive;                // struct MulleZipArchive *, if zip backed
}
```

Declared properties (copied, owned):

```objc
@property( copy) char   *pathUTF8String;
@property( copy) char   *executablePathUTF8String;
```

- **`pathUTF8String`** — the bundle root directory. The getter returns the owned
  ivar; the setter (`setPathUTF8String:`) makes an owned copy, so mutating the
  caller's buffer afterwards does not affect the bundle.
- **`executablePathUTF8String`** — full path to the executable or shared library
  this bundle represents. It is computed lazily: if the bundle path is a file it
  is used verbatim, otherwise the platform category is asked (and may return
  `NULL`).

**Class (factory) methods:**

```objc
+ (instancetype) mainBundle;
+ (instancetype) embeddedBundle;
```

- `mainBundle` — an autoreleased bundle for the running executable. Its path is
  the executable's parent directory; its executable path is the executable.
  Returns `nil` if the platform cannot determine the executable path.
- `embeddedBundle` — an autoreleased bundle backed by a zip archive appended to
  the main executable (payload after the last End-Of-Central-Directory record).
  Returns `nil` if there is no such archive. The archive is mmap'd eagerly when
  the bundle is created.

**Instance creation (alloc/init form):**

```objc
- (instancetype) initWithPathUTF8String:(char *) path;
- (instancetype) initWithZipPathUTF8String:(char *) path;
```

- `initWithPathUTF8String:` — initializes a bundle rooted at `path`. Returns
  `nil` for a `NULL` or empty path. A directory path is a resource root with no
  executable; a file path is treated as the executable.
- `initWithZipPathUTF8String:` — initializes a bundle backed by a zip archive at
  `path`, mapped read-only. Only STORED entries are served. Returns `nil` if the
  file does not exist or is not a usable zip.

**Preferred factories (autoreleased):**

```objc
+ (instancetype) mulleBundleWithPathUTF8String:(char *) path;
+ (instancetype) mulleBundleWithZipPathUTF8String:(char *) path;
```

These are preferred over `alloc`/`init`/`autorelease`.

**Address lookup:**

```objc
+ (instancetype) bundleForAddress:(void *) address;
```

- Returns an autoreleased bundle (with its address range set) for the loaded
  image that contains `address` (e.g. a function or class pointer), or `nil` if
  `address` is `NULL` or not attributable. Does not use
  `NSString`/`NSArray`/`NSDictionary`.

**Shared library loading:**

```objc
- (BOOL) isLoaded;
- (BOOL) loadBundle;
- (BOOL) unloadBundle;

- (void *) lookupSymbolUTF8String:(char *) name;
```

- `isLoaded` — `YES` while a dlopen handle is held.
- `loadBundle` — `YES` if already loaded, otherwise loads the executable/shared
  library. Returns `NO` on failure (e.g. path not readable).
- `unloadBundle` — `NO` if not currently loaded, otherwise unloads and returns
  `YES`.
- `lookupSymbolUTF8String:` — resolves `name` against the loaded handle; returns
  `NULL` if `name` is `NULL` or the bundle is not loaded.

**Resource location:**

```objc
- (char *) resourcePathUTF8String;

- (char *) pathForResourceUTF8String:(char *) name
                              ofType:(char *) extension
                         inDirectory:(char *) subdirectory;
```

- `resourcePathUTF8String` — the platform resource directory (see the POSIX
  layout above), or the bundle path if no platform implementation applies. The
  returned `char *` is autoreleased; do not free it.
- `pathForResourceUTF8String:ofType:inDirectory:` — builds
  `<resourcePath>/<subdirectory>/<name>.<extension>` and returns it only if it
  is a readable file; otherwise returns `NULL`. `subdirectory` may be `NULL`.
  `extension` may be `NULL`/empty (no dot appended). Returns `NULL` for a `NULL`
  `name`.

**Raw data access (zip/embedded bundles):**

```objc
- (void *) dataForResourceUTF8String:(char *) name
                              ofType:(char *) extension
                         inDirectory:(char *) subdirectory
                              length:(size_t *) length;
```

- Returns the raw bytes of a resource if the bundle can serve data directly
  (a zip or embedded bundle). Returns `NULL` and sets `*length` (if non-`NULL`)
  to `0` if not found or not supported. The returned pointer stays valid for the
  lifetime of the bundle (it points into the mapped archive) and must **NOT** be
  freed. Leading `/` in the derived zip path is stripped, since zip entries have
  no leading slash.

**Address containment:**

```objc
- (BOOL) containsAddress:(void *) address;
```

- `YES` when `address` lies in this bundle's `[start, end)` range (used to map a
  class back to its bundle). With an unset range (start == end == `NULL`) it is
  always `NO`.

**Optional platform methods** (implemented by the platform categories, declared
`@optional` so the core can forward to them):

```objc
@optional

+ (char *) _mainExecutablePathUTF8String;
- (char *) _resourcePathUTF8String;
- (char *) _executablePathUTF8String;
- (BOOL) _loadBundle;
- (BOOL) _unloadBundle;
- (void *) _lookupSymbolUTF8String:(char *) name;
```

### 3.2. `MulleZipArchive.h`

A minimal, dependency free zip reader. Only STORED (uncompressed) entries can be
served. This header is **not** pulled in by the umbrella header; import
`<MulleObjCBundleFoundation/MulleZipArchive.h>` explicitly when using it.

```c
struct MulleZipArchive;
```

Open / close:

```c
struct MulleZipArchive    *MulleZipArchiveOpenBytes( void *bytes, size_t length);
struct MulleZipArchive    *MulleZipArchiveOpenFile( char *path);
struct MulleZipArchive    *MulleZipArchiveOpenFileDescriptor( int fd);
void   MulleZipArchiveClose( struct MulleZipArchive *archive);
```

- `MulleZipArchiveOpenBytes` — open from an already-mapped/caller-owned memory
  range. The bytes are **not** freed on close. Returns `NULL` for a `NULL`
  pointer or zero length.
- `MulleZipArchiveOpenFile` — open by mapping the file at `path` read-only.
- `MulleZipArchiveOpenFileDescriptor` — open by mapping an already open file
  descriptor. The descriptor **stays open** with the caller (on Windows the CRT
  descriptor is translated to its underlying `HANDLE`).
- `MulleZipArchiveClose` — free entries and unmap if the archive owns the
  mapping. Safe to call with `NULL`.

Embedded:

```c
struct MulleZipArchive    *MulleZipArchiveOpenEmbeddedInFile( char *path);
```

- Locate a zip archive appended to the given file (e.g. the running executable)
  and map it. The leading (non-zip) bytes are ignored; the EOCD is found by
  scanning backwards. Returns `NULL` if no valid archive is found.

Entry lookup:

```c
void   *MulleZipArchiveDataForPath( struct MulleZipArchive *archive,
                                    char *path,
                                    size_t *length);
```

- Returns a pointer to the (STORED) contents of the entry named `path`, or
  `NULL` if not found / not stored. `*length` (if non-`NULL`) receives the size
  and is set to `0` on failure. The pointer stays valid as long as the archive
  is open.

### 3.3. `MulleObjCBundleFoundation.h`

The umbrella header. It imports `MulleBundle.h` and exposes the version macros
and accessors.

```c
#define MULLE_OBJC_BUNDLE_FOUNDATION_VERSION  ((0UL << 20) | (7 << 8) | 56)

static inline unsigned int   MulleObjCBundleFoundation_get_version_major( void);
static inline unsigned int   MulleObjCBundleFoundation_get_version_minor( void);
static inline unsigned int   MulleObjCBundleFoundation_get_version_patch( void);

MULLE_OBJC_BUNDLE_FOUNDATION_GLOBAL
uint32_t   MulleObjCBundleFoundation_get_version( void);
```

- `MULLE_OBJC_BUNDLE_FOUNDATION_VERSION` packs major/minor/patch as
  `(major << 20) | (minor << 8) | patch`.
- The three `static inline` accessors decode the major, minor and patch
  components; `MulleObjCBundleFoundation_get_version` returns the packed value
  out-of-line.

### 3.4. `MulleBundle-Private.h` — Shared Helpers

This header is named "Private" but is exported and is imported by the tests
(`<MulleObjCBundleFoundation/MulleBundle-Private.h>`). It declares the shared
path and file helpers plus the loaded-image enumeration used by
`+bundleForAddress:`.

String helpers (autoreleased results, do not free):

```c
static inline char   *MulleBundleStrdupUTF8String( char *s);
static inline char   *MulleBundleOwnedStrdupUTF8String( char *s);
```

- `MulleBundleStrdupUTF8String` — autoreleased UTF-8 duplicate (valid until the
  pool drains).
- `MulleBundleOwnedStrdupUTF8String` — owned (`malloc`'d) UTF-8 duplicate,
  freed with `free()`; used for ivars.

Path helpers (all return autoreleased results):

```c
char   *MulleBundlePathJoinUTF8String( char *a, char *b);
char   *MulleBundlePathAppendExtensionUTF8String( char *name, char *extension);
char   *MulleBundlePathDeleteLastComponentUTF8String( char *path);
char   *MulleBundlePathDeleteExtensionUTF8String( char *path);
char   *MulleBundlePathLastComponentUTF8String( char *path);
```

- `MulleBundlePathJoinUTF8String` — join `a` and `b` with a single `/`. Returns
  `NULL` if `a` is `NULL`; if `b` is `NULL`/empty returns a copy of `a`.
- `MulleBundlePathAppendExtensionUTF8String` — return `name` + `"." + extension`;
  returns a copy of `name` when `extension` is `NULL`/empty, and `NULL` when
  `name` is `NULL`.
- `MulleBundlePathDeleteLastComponentUTF8String` — strip the last path
  component (`/a/b/c` -> `/a/b`, `/a` -> `/`, `a` -> `.`). `NULL` for `NULL`.
- `MulleBundlePathDeleteExtensionUTF8String` — strip a trailing `.ext` from the
  last component; a path without a dot is returned unchanged.
- `MulleBundlePathLastComponentUTF8String` — the final path component
  (`/a/b/c` -> `c`); `NULL` for `NULL`.

File tests:

```c
BOOL   MulleBundleIsDirectory( char *path);
BOOL   MulleBundleIsReadableFile( char *path);
```

- `MulleBundleIsDirectory` — `YES` if `path` is an existing directory.
- `MulleBundleIsReadableFile` — `YES` if `path` is non-empty and readable.

Loaded images (used to map an address back to a bundle):

```c
struct _MulleBundleImage
{
   char        *pathUTF8String;
   void        *start;
   void        *end;
};

struct _MulleBundleImage   *MulleBundleCopyLoadedImageList( void);
void   MulleBundleFreeLoadedImageList( struct _MulleBundleImage *images);
```

- `struct _MulleBundleImage` describes one loaded image: an owned path and its
  address range.
- `MulleBundleCopyLoadedImageList` — returns an owned array terminated by an
  entry with `pathUTF8String == NULL`. Returns `NULL` if enumeration is not
  supported on the platform.
- `MulleBundleFreeLoadedImageList` — free the array returned above (frees each
  path and the array itself); safe with `NULL`.

Private category (internal plumbing, not for general use):

```objc
@interface MulleBundle( Private)

- (void) _setStartAddress:(void *) start
                     end:(void *) end;

@end
```

### 3.5. `MulleObjCDeps+MulleObjCBundleFoundation.h`

Public dependency registration required so other libraries can declare this
library in their `MulleObjcLoader` class.

```objc
@interface MulleObjCDeps( MulleObjCBundleFoundation)

+ (struct _mulle_objc_dependency *) dependencies;

@end
```

## 4. Performance Characteristics

- `+mainBundle` / `+embeddedBundle`: the executable path lookup is O(1)-ish
  (`readlink` on Linux, `_NSGetExecutablePath` on Darwin). `+embeddedBundle`
  additionally mmaps the executable and scans backwards for the EOCD, which is
  O(archive tail) bounded by the maximum 64 KB zip comment.
- Resource lookup (`pathForResourceUTF8String:...`, `resourcePathUTF8String`)
  performs `stat`/`access` filesystem calls; cost is dominated by the OS, not
  the path string math (which is linear in path length).
- `MulleZipArchiveDataForPath` is a **linear scan** O(n) over the central
  directory entries per call — fine for small asset archives, not for large
  catalogs of repeated lookups.
- Zip archives are **mmap'd**, so opening is cheap and entry data is served
  without copying; the returned pointers alias the mapping.
- `MulleBundleCopyLoadedImageList` enumerates process images
  (`dl_iterate_phdr` on Linux, `_dyld_image_count` on Darwin); `bundleForAddress:`
  is O(number of loaded images).
- **Thread safety:** none of this is synchronized. `MulleBundle` mutates its
  ivars (`_handle`, `_executablePathUTF8String`, `_startAddress`/`_endAddress`)
  lazily, so do not share one bundle across threads without external locking.
  A single `MulleZipArchive` is read-only after open and may be shared for
  reads.

## 5. AI Usage Recommendations & Patterns

- **Best practices**
  - Prefer the autoreleased factories (`+mainBundle`, `+embeddedBundle`,
    `+mulleBundleWithPathUTF8String:`, `+mulleBundleWithZipPathUTF8String:`,
    `+bundleForAddress:`) over `alloc`/`init`/`autorelease`.
  - Always pair `loadBundle` with `unloadBundle`; both are idempotent in the
    sense that loading twice returns `YES` and unloading when not loaded returns
    `NO`.
  - For embedded assets build the archive **stored** (`zip -0`) and append it to
    the executable (`cat mygame assets.zip > mygame.embedded`); compressed
    entries are not served.
  - When returning `char *` from `resourcePathUTF8String` or the path helpers,
    treat it as autoreleased — valid until the pool drains, never `free` it.
  - Use `+bundleForAddress:` / `-containsAddress:` to attribute a class or
    function pointer back to its image.
- **Common pitfalls**
  - `dataForResourceUTF8String:...` only works for zip/embedded bundles; for a
    plain path bundle it returns `NULL`. Use `pathForResourceUTF8String:...` for
    filesystem bundles.
  - The pointer returned by `dataForResourceUTF8String:...` is borrowed and
    points into the mapping: do not `free` it, and do not use it after the bundle
    (and hence its archive) is deallocated.
  - Do not access the `_`-prefixed ivars (`_pathUTF8String`, `_handle`,
    `_zipArchive`, ...) directly; use the accessors.
  - `MulleBundle` is string free: there are no `NSString`-based methods. All
    strings are UTF-8 C strings, and the accessors use the `UTF8String` suffix.
  - `resourcePathUTF8String` and the path helpers return autoreleased memory;
    copy with `MulleBundleOwnedStrdupUTF8String` if you must keep it beyond the
    pool.
  - The umbrella header does **not** include `MulleZipArchive.h`; import it
    explicitly for the C zip API.
- **Idiomatic usage**
  - Locate files: `[[MulleBundle mainBundle] resourcePathUTF8String]` then
    `pathForResourceUTF8String:ofType:inDirectory:`.
  - Ship assets in one file: `[MulleBundle embeddedBundle]` +
    `dataForResourceUTF8String:ofType:inDirectory:length:`.
  - Load a plugin: `mulleBundleWithPathUTF8String:` then `loadBundle`,
    `lookupSymbolUTF8String:`, and `unloadBundle`.

## 6. Integration Examples

### Example 1: Locate a Resource and Load a Shared Library

```objc
#import <MulleObjCBundleFoundation/MulleObjCBundleFoundation.h>

#include <stdio.h>

int   main( void)
{
   MulleBundle   *bundle;
   char          *path;
   void          *symbol;

   bundle = [MulleBundle mainBundle];          // exe -> <root>/share/<name>
   path   = [bundle resourcePathUTF8String];
   mulle_printf( "resources live in %s\n", path);

   path = [bundle pathForResourceUTF8String:"levels"
                                      ofType:"txt"
                                 inDirectory:"data"];
   if( path)
      mulle_printf( "level file: %s\n", path);

   if( [bundle loadBundle])
   {
      symbol = [bundle lookupSymbolUTF8String:"game_main"];
      if( symbol)
         ((void (*)( void)) symbol)();
      [bundle unloadBundle];
   }

   return( 0);
}
```

### Example 2: Read an Asset Embedded in the Executable

```objc
#import <MulleObjCBundleFoundation/MulleObjCBundleFoundation.h>

#include <stdio.h>

int   main( void)
{
   MulleBundle   *bundle;
   size_t        length;
   void          *bytes;

   bundle = [MulleBundle embeddedBundle];
   if( ! bundle)
      return( 1);

   bytes = [bundle dataForResourceUTF8String:"title"
                                       ofType:"png"
                                  inDirectory:"images"
                                       length:&length];
   if( bytes)
      mulle_printf( "title.png is %zu bytes at %p\n", length, bytes);

   return( 0);
}
```

### Example 3: Open a Zip Archive with the C API

```c
#import <MulleObjCBundleFoundation/MulleZipArchive.h>

#include <stdio.h>

int   main( void)
{
   struct MulleZipArchive   *archive;
   void                     *data;
   size_t                   length;

   archive = MulleZipArchiveOpenFile( "assets.zip");
   if( ! archive)
      return( 1);

   data = MulleZipArchiveDataForPath( archive, "sprites/hero.txt", &length);
   if( data)
      printf( "hero.txt is %zu bytes\n", length);

   MulleZipArchiveClose( archive);
   return( 0);
}
```

### Example 4: Map an Address Back to Its Bundle

```objc
#import <MulleObjCBundleFoundation/MulleObjCBundleFoundation.h>

static void   some_function( void)
{
}

int   main( void)
{
   MulleBundle   *bundle;
   void          *address;

   address = (void *) &some_function;
   bundle  = [MulleBundle bundleForAddress:address];
   if( bundle && [bundle containsAddress:address])
   {
      // 'bundle' owns the loaded image that contains some_function
   }

   return( 0);
}
```

## 7. Dependencies

- `MulleObjC` — the only direct mulle-sde library dependency (declared in
  `.mulle/etc/sourcetree/config` and `clib.json`). It provides `MulleObject`,
  the `MulleObjCAllocation` helpers (`MulleObjCCallocAutoreleased`) and
  `mulle_printf`, and the `MulleObjCDeps` machinery used by this library.
- `mulle-mmap` — used by `MulleZipArchive.c` (`#include
  <mulle-mmap/mulle-mmap.h>`) to map archives; supplied transitively through
  `MulleObjC` rather than declared as a direct dependency.
- Platform facilities: POSIX `dlfcn` (`dlopen`/`dlclose`/`dlsym`), Linux
  `<link.h>` (`dl_iterate_phdr`) and `/proc/self/exe`, Darwin
  `<mach-o/dyld.h>` (`_dyld_*`, `_NSGetExecutablePath`).
