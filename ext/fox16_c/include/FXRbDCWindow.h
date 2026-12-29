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

/**
 * An open FXDCWindow holds a raw pointer to its drawable and uses it in end().
 * So it must be ended before the drawable is destroyed. To ensure this, all DCs
 * that are created by Ruby code are tracked by their drawable while they're open.
 */
class FXRbDCWindow : public FXDCWindow {
#include "FXRbDCVirtuals.h"
private:
  FXDrawable* drawable;  // The drawable we're connected to, or NULL if ended

  void track(FXDrawable* d);
  void untrack();
public:
  /// Construct for painting in response to expose;
  /// This sets the clip rectangle to the exposed rectangle
  FXRbDCWindow(FXDrawable* d,FXEvent* event) : FXDCWindow(d,event),drawable(NULL){
    FXRbRegisterAppSensitiveObject(this);
    track(d);
    }

  /// Construct for normal drawing;
  /// This sets clip rectangle to the whole drawable
  FXRbDCWindow(FXDrawable* d) : FXDCWindow(d),drawable(NULL){
    FXRbRegisterAppSensitiveObject(this);
    track(d);
    }

  // Begin and end with tracking of the drawable.
  // They hide the non-virtual methods of FXDCWindow.
  void begin(FXDrawable* d);
  void end();

  // Return the drawable or NULL if this DC is ended
  FXDrawable* getDrawable() const { return drawable; }

  // Destroy all DCs whose Ruby object has been garbage collected.
  // Must be called before a new DC is created and not while in GC.
  static void destroyCollected();

  // End all open DCs that draw to the given object or to a child window of it
  static void endAllOf(const void* foxObj);

  // Helper for FXDCWindow initialization block
  static VALUE endit(VALUE obj);

  // Mark dependencies for the GC
  static void markfunc(FXDCWindow* self);

  // Called when the Ruby object is garbage collected
  static void freefunc(FXDCWindow* self);

  // Destructor
  virtual ~FXRbDCWindow();
  };

#endif
