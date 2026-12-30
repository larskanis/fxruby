/***********************************************************************
 * FXRuby -- the Ruby language bindings for the FOX GUI toolkit.
 * Copyright (c) 2001-2009 by Lyle Johnson. All Rights Reserved.
 *
 * This library is free software; you can redistribute it and/or
 * modify it under the terms of the GNU Lesser General Public
 * License as published by the Free Software Foundation; either
 * version 2.1 of the License, or (at your option) any later version.
 *
 * This library is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
 * Lesser General Public License for more details.
 *
 * You should have received a copy of the GNU Lesser General Public
 * License along with this library; if not, write to the Free Software
 * Foundation, Inc., 59 Temple Place, Suite 330, Boston, MA  02111-1307  USA
 *
 * For further information please contact the author by e-mail
 * at "lyle@lylejohnson.name".
 ***********************************************************************/

/***********************************************************************
 * $Id: FXRbDCWindow.h 2372 2006-04-20 00:38:08Z lyle $
 ***********************************************************************/

#ifndef FXRBDCWINDOW_H
#define FXRBDCWINDOW_H

class FXRbDCWindow : public FXDCWindow {
#include "FXRbDCVirtuals.h"
private:
  // Ruby source location where this DC was created
  FXString srcfile;
  FXint    srcline;
public:
  /// Construct for painting in response to expose;
  /// This sets the clip rectangle to the exposed rectangle
  FXRbDCWindow(FXDrawable* drawable,FXEvent* event) : FXDCWindow(drawable,event),srcfile(rb_sourcefile()),srcline(rb_sourceline()){
    FXRbRegisterAppSensitiveObject(this);
    }

  /// Construct for normal drawing;
  /// This sets clip rectangle to the whole drawable
  FXRbDCWindow(FXDrawable* drawable) : FXDCWindow(drawable),srcfile(rb_sourcefile()),srcline(rb_sourceline()){
    FXRbRegisterAppSensitiveObject(this);
    }

  // Is end() still to be called?
  bool isOpen() const { return surface!=NULL; }

  // Unregister a DC which wasn't ended and warn about it, but don't destroy it.
  // The destructor calls end(), but the drawable is possibly already destroyed.
  void leak();

  // Helper for FXDCWindow initialization block
  static VALUE endit(VALUE obj){
    FXDCWindow* dc=(FXDCWindow*)FXRbConvertPtr(obj, NULL, 0);
    FXASSERT(dc!=0);
    dc->end();
    return Qnil;
    }

  // Mark dependencies for the GC
  static void markfunc(FXDCWindow* self);
  static void freefunc(FXDCWindow* self);

  // Destructor
  virtual ~FXRbDCWindow(){
    FXTRACE((100,"FXRbDCWindow::~FXRbDCWindow() %p\n",this));
    FXRbUnregisterRubyObj(this);
    FXRbUnregisterAppSensitiveObject(this);
    }
  };

#endif
