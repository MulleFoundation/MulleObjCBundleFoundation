#import <MulleObjCBundleFoundation/MulleObjCBundleFoundation.h>

#include <string.h>


static int   check( char *label, BOOL flag)
{
   mulle_printf( "%s: %s\n", label, flag ? "OK" : "FAIL");
   return( flag ? 0 : 1);
}


int   main( int argc, char *argv[])
{
   MulleBundle   *bundle;
   char          *path;
   int           errors;

   errors = 0;

   // init with NULL / empty -> nil
   errors += check( "init NULL path", [[[MulleBundle alloc] initWithPathUTF8String:NULL] autorelease] == nil);
   errors += check( "init empty path", [[[MulleBundle alloc] initWithPathUTF8String:""] autorelease] == nil);

   // init with a plain path
   bundle = [[[MulleBundle alloc] initWithPathUTF8String:"/tmp"] autorelease];
   errors += check( "init /tmp", bundle != nil);
   errors += check( "path is /tmp", strcmp( [bundle pathUTF8String], "/tmp") == 0);

   // a directory is not an executable (platform category returns NULL)
   errors += check( "dir has no executable", [bundle executablePathUTF8String] == NULL);

   // not loaded
   errors += check( "not loaded", [bundle isLoaded] == NO);
   errors += check( "unload when not loaded", [bundle unloadBundle] == NO);
   errors += check( "lookup without handle", [bundle lookupSymbolUTF8String:"foo"] == NULL);
   errors += check( "lookup NULL name", [bundle lookupSymbolUTF8String:NULL] == NULL);

   // containsAddress with unset range (start=end=NULL) is always NO
   errors += check( "containsAddress unset", [bundle containsAddress:(void *) 0x1234] == NO);

   // resource path for a non-executable bundle falls back to path
   path = [bundle resourcePathUTF8String];
   errors += check( "resourcePath non-exec", path && strcmp( path, "/tmp") == 0);

   // pathForResource on empty directory returns NULL
   errors += check( "pathForResource missing", [bundle pathForResourceUTF8String:"nope"
                                                               ofType:"txt"
                                                          inDirectory:NULL] == NULL);
   errors += check( "pathForResource NULL name", [bundle pathForResourceUTF8String:NULL
                                                                ofType:"txt"
                                                           inDirectory:NULL] == NULL);

   // setPath is copied (owned), not aliased
   {
      char   buffer[ 32];

      strcpy( buffer, "/tmp/x");
      [bundle setPathUTF8String:buffer];
      buffer[ 0] = 'Z';  // mutate original
      errors += check( "path is copied", strcmp( [bundle pathUTF8String], "/tmp/x") == 0);
   }

   // nonexistent shared library fails to load
   bundle = [[[MulleBundle alloc] initWithPathUTF8String:"/nonexistent/libnope.so"] autorelease];
   errors += check( "nonexistent load fails", [bundle loadBundle] == NO);
   errors += check( "nonexistent not loaded", [bundle isLoaded] == NO);

   // a non-directory path is taken as the executable verbatim
   errors += check( "non-dir path is executable",
                    bundle && strcmp( [bundle executablePathUTF8String], "/nonexistent/libnope.so") == 0);

   return( errors ? 1 : 0);
}
