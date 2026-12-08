#import <MulleObjCBundleFoundation/MulleObjCBundleFoundation.h>
#import <MulleObjCBundleFoundation/MulleBundle-Private.h>

#include <string.h>
#include <dlfcn.h>


static int   check( char *label, BOOL flag)
{
   mulle_printf( "%s: %s\n", label, flag ? "OK" : "FAIL");
   return( flag ? 0 : 1);
}


int   main( int argc, char *argv[])
{
   MulleBundle                *bundle;
   struct _MulleBundleImage   *images;
   struct _MulleBundleImage   *p;
   void                       *address;
   int                        errors;
   int                        count;

   errors = 0;

   //
   // the address of a function in this executable must be attributable
   //
   address = (void *) &check;
   bundle  = [MulleBundle bundleForAddress:address];
   errors += check( "bundleForAddress &check", bundle != nil);

   if( bundle)
   {
      char   *path;

      path = [bundle pathUTF8String];
      errors += check( "bundle has path", path != NULL);
      errors += check( "bundle contains address", [bundle containsAddress:address]);

      // an address outside any known image is not contained
      errors += check( "does not contain bogus", [bundle containsAddress:(void *) 0x1] == NO);
   }

   // NULL address yields nil
   errors += check( "bundleForAddress NULL", [MulleBundle bundleForAddress:NULL] == nil);

   //
   // the enumeration list must be non-empty and NULL terminated
   //
   images = MulleBundleCopyLoadedImageList();
   errors += check( "image list exists", images != NULL);

   if( images)
   {
      count = 0;
      for( p = images; p->pathUTF8String; p++)
      {
         if( ! p->pathUTF8String || ! p->start || ! p->end)
         {
            errors += check( "image entry complete", NO);
            break;
         }
         count++;
      }
      errors += check( "image list non-empty", count > 0);
      MulleBundleFreeLoadedImageList( images);
   }

   return( errors ? 1 : 0);
}
