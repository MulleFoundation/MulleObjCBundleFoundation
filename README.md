# MulleObjCBundleFoundation

#### 🧳 Find resources, load libraries, read embedded zip assets

MulleObjCBundleFoundation provides **`MulleBundle`**, which finds your
resources, loads and unloads shared libraries, and reads assets straight out of
a zip archive embedded in the executable.


| Release Version                                       | Release Notes  | AI Documentation
|-------------------------------------------------------|----------------|---------------
| ![Mulle kybernetiK tag](https://img.shields.io/github/tag/MulleFoundation/MulleObjCBundleFoundation.svg) [![Build Status](https://github.com/MulleFoundation/MulleObjCBundleFoundation/workflows/CI/badge.svg)](//github.com/MulleFoundation/MulleObjCBundleFoundation/actions) | [RELEASENOTES](RELEASENOTES.md) | [DeepWiki for MulleObjCBundleFoundation](https://deepwiki.com/MulleFoundation/MulleObjCBundleFoundation)


## API

| Class / Function                   | Description
|------------------------------------|--------------------------------------------
| `MulleBundle`                      | Find resources, load libraries, read embedded zip assets
| `MulleZipArchiveOpenBytes`         | Open a zip from a caller owned memory range
| `MulleZipArchiveOpenFile`          | Open a zip by mapping a file read-only
| `MulleZipArchiveOpenFileDescriptor`| Open a zip by mapping an open file descriptor
| `MulleZipArchiveOpenEmbeddedInFile`| Open a zip appended to a file (e.g. the executable)
| `MulleZipArchiveDataForPath`       | Get a pointer to a STORED entry's contents
| `MulleZipArchiveClose`             | Close the archive and unmap it


## Documentation & Guides

* [API Summary](asset/dox/api/toc)

## Usage

Locate a resource, load a library and look up a symbol:

``` objc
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
```

Embed assets by appending a **stored** zip to your executable and reading
them straight from memory:

``` sh
# build the stored archive and glue it onto the executable
zip -0 -r assets.zip assets/
cat mygame assets.zip > mygame.embedded
```

``` objc
MulleBundle   *bundle;
size_t        length;
void          *bytes;

bundle = [MulleBundle embeddedBundle];
bytes  = [bundle dataForResourceUTF8String:"title"
                                    ofType:"png"
                               inDirectory:"images"
                                    length:&length];
if( bytes)
   mulle_printf( "title.png is %zu bytes at %p\n", length, bytes);
```

The returned `bytes` point into the mapped archive and stay valid for the
lifetime of the bundle. Entries are stored uncompressed (`zip -0`). To list
your assets, add a **MANIFEST** text file to the archive and read it back with
the same call.


## Requirements

|   Requirement         | Release Version  | Description
|-----------------------|------------------|---------------
| [MulleObjC](https://github.com/mulle-objc/MulleObjC) | ![Mulle kybernetiK tag](https://img.shields.io/github/tag/mulle-objc/MulleObjC.svg) [![Build Status](https://github.com/mulle-objc/MulleObjC/workflows/CI/badge.svg?branch=release)](https://github.com/mulle-objc/MulleObjC/actions/workflows/mulle-sde-ci.yml) | 💎 A collection of Objective-C root classes for mulle-objc

### You are here

![Overview](overview.dot.svg)

## Add

Use [mulle-sde](https://mulle-sde.github.io/) to add MulleObjCBundleFoundation to your project:

``` sh
mulle-sde add github:MulleFoundation/MulleObjCBundleFoundation
```

## Install

Use [mulle-sde](https://mulle-sde.github.io/) to build and install MulleObjCBundleFoundation and all dependencies:

``` sh
mulle-sde install --prefix /usr/local \
   https://github.com/MulleFoundation/MulleObjCBundleFoundation/archive/latest.tar.gz
```

### Manual Installation

Install the requirements:

| Requirements                                 | Description
|----------------------------------------------|-----------------------
| [MulleObjC](https://github.com/mulle-objc/MulleObjC)             | 💎 A collection of Objective-C root classes for mulle-objc

Download the latest [tar](https://github.com/MulleFoundation/MulleObjCBundleFoundation/archive/refs/tags/latest.tar.gz) or [zip](https://github.com/MulleFoundation/MulleObjCBundleFoundation/archive/refs/tags/latest.zip) archive and unpack it.

Install **MulleObjCBundleFoundation** into `/usr/local` with [cmake](https://cmake.org):

``` sh
PREFIX_DIR="/usr/local"
cmake -B build                               \
      -DMULLE_SDK_PATH="${PREFIX_DIR}"       \
      -DCMAKE_INSTALL_PREFIX="${PREFIX_DIR}" \
      -DCMAKE_PREFIX_PATH="${PREFIX_DIR}"    \
      -DCMAKE_BUILD_TYPE=Release &&
cmake --build build --config Release &&
cmake --install build --config Release
```

## Author

[Nat!](https://mulle-kybernetik.com/weblog) for Mulle kybernetiK  


