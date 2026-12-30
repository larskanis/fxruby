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
 * $Id: FXRbDCPrint.h 2372 2006-04-20 00:38:08Z lyle $
 ***********************************************************************/

#ifndef FXRBDCPRINT_H
#define FXRBDCPRINT_H

class FXRbDCPrint : public FXDCPrint {
#include "FXRbDCVirtuals.h"
private:
  // Ruby source location where this DC was created
  FXString srcfile;
  FXint    srcline;
  // Is endPrint() still to be called?
  bool     printing;
public:
  // Constructor
  FXRbDCPrint(FXApp* app) : FXDCPrint(app),srcfile(rb_sourcefile()),srcline(rb_sourceline()),printing(false){
    FXRbRegisterAppSensitiveObject(this);
    }

  // Track whether a print job is open, since FXDCPrint doesn't reset psout in endPrint().
  // These functions are not virtual in libfox, so that FXDCPrint.i has to call them explicitly.
  FXbool beginPrint(FXPrinter& job){
    FXbool ok=FXDCPrint::beginPrint(job);
    if(ok) printing=true;
    return ok;
    }
  FXbool endPrint(){
    printing=false;
    return FXDCPrint::endPrint();
    }

  // Mark dependencies for the GC
  static void markfunc(FXDCPrint* self);
  static void freefunc(FXDCPrint* self);

  // Destructor
  virtual ~FXRbDCPrint(){
    FXTRACE((100,"FXRbDCPrint::~FXRbDCPrint() %p\n",this));
    if(printing) FXRbWarnNotEnded(srcfile,srcline,"FXDCPrint was not ended, so that the output is incomplete and not closed. Call FXDCPrint#endPrint or use the block form of FXDCPrint#beginPrint");
    FXRbUnregisterRubyObj(this);
    FXRbUnregisterAppSensitiveObject(this);
    }
  };

#endif
