/***********************************************************************
 * FXRuby -- the Ruby language bindings for the FOX GUI toolkit.
 *
 * Lifetime management of FXDCWindow objects created by Ruby code.
 ***********************************************************************/

#include "swigruby.h"

#ifdef TYPE
#undef TYPE
#endif

#include <map>
#include <set>

#include "FXRbCommon.h"

typedef std::set<FXRbDCWindow*> DCSet;
typedef std::map<FXDrawable*,DCSet> DCMap;

// Open DCs by drawable. All drawables in this map are alive.
// Allocated on the heap, so that they're still valid while the process exits.
static DCMap& open_dcs=*new DCMap;

// DCs without a Ruby object, waiting for destruction
static DCSet& collected_dcs=*new DCSet;

// Each open DC allocates limited system resources (HDC, pen and brush on Windows,
// a XRender picture on X11), but the ruby GC only sees a tiny object.
// So trigger the GC explicitly, when too many DCs are left open.
static const size_t MIN_GC_THRESHOLD=100;
static size_t open_count=0;
static size_t gc_threshold=MIN_GC_THRESHOLD;


void FXRbDCWindow::track(FXDrawable* d){
  FXASSERT(drawable==NULL);
  open_dcs[d].insert(this);
  drawable=d;
  open_count++;
  }


void FXRbDCWindow::untrack(){
  if(drawable){
    DCMap::iterator it=open_dcs.find(drawable);
    FXASSERT(it!=open_dcs.end());
    it->second.erase(this);
    if(it->second.empty()) open_dcs.erase(it);
    drawable=NULL;
    open_count--;
    }
  }


void FXRbDCWindow::begin(FXDrawable* d){
  // Release resources of the previous drawable, if end() wasn't called
  end();
  FXDCWindow::begin(d);
  track(d);
  }


void FXRbDCWindow::end(){
  if(drawable){
    FXDCWindow::end();
    untrack();
    }
  }


static void delete_collected_dcs(){
  while(!collected_dcs.empty()){
    delete *collected_dcs.begin();   // removes itself from the set
    }
  }


void FXRbDCWindow::destroyCollected(){
  delete_collected_dcs();
  if(open_count>=gc_threshold){
    rb_gc();
    delete_collected_dcs();
    // Avoid to run the GC repeatedly, if the DCs are still in use
    gc_threshold=FXMAX(MIN_GC_THRESHOLD,2*open_count);
    }
  }


void FXRbDCWindow::endAllOf(const void* foxObj){
  DCMap::iterator it=open_dcs.begin();
  while(it!=open_dcs.end()){
    FXDrawable* d=it->first;
    FXbool affected=(static_cast<const void*>(d)==foxObj);
    if(!affected){
      // Child windows are destroyed by their parent
      for(FXWindow* w=dynamic_cast<FXWindow*>(d); w && !affected; w=w->getParent()){
        affected=(static_cast<const void*>(w)==foxObj);
        }
      }
    // Ending the last DC of a drawable removes the map entry
    ++it;
    if(affected){
      DCSet dcs=open_dcs[d];
      for(DCSet::iterator dc=dcs.begin(); dc!=dcs.end(); ++dc) (*dc)->end();
      }
    }
  }


VALUE FXRbDCWindow::endit(VALUE obj){
  FXDCWindow* dc=(FXDCWindow*)FXRbConvertPtr(obj, NULL, 0);
  FXASSERT(dc!=0);
  static_cast<FXRbDCWindow*>(dc)->end();
  return Qnil;
  }


void FXRbDCWindow::freefunc(FXDCWindow* self){
  if(self!=0){
    // FXRbIsBorrowed() is also true for unregistered callback objects,
    // which are possibly on the stack of libfox and must not be touched.
    if(FXRbIsBorrowed(self)){
      FXRbUnregisterRubyObj(self);
      return;
      }
    FXRbDCWindow* dc=static_cast<FXRbDCWindow*>(self);
    if(!dc->getDrawable()){
      delete dc; // already ended; also unregisters it
      return;
      }
    FXRbUnregisterRubyObj(self);
    // Don't end the DC while in GC. On X11 all DCs share the GC of the visual, so that
    // end() resets the colors, clipping, etc. of a DC which is currently in use.
    collected_dcs.insert(dc);
    }
  }


FXRbDCWindow::~FXRbDCWindow(){
  FXTRACE((100,"FXRbDCWindow::~FXRbDCWindow() %p\n",this));
  end();
  if(collected_dcs.erase(this)==0) FXRbUnregisterRubyObj(this);
  FXRbUnregisterAppSensitiveObject(static_cast<FXDC*>(this));
  }
