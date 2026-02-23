# Third-Party Notices

This file contains notices for third-party software included in or
required by GRIM.

---

## MATPOWER Case Data Files

**Location**: `MatpowerCase/` and `GridData/IEEE30/case_ieee30.m`

The files in the `MatpowerCase/` directory are test case data files
derived from [MATPOWER](https://matpower.org/), an open-source
MATLAB/Octave power system simulation package.

**License**: 3-Clause BSD License

```
Copyright (c) 1996-2024, Power Systems Engineering Research Center (PSERC)
and individual contributors (see AUTHORS file at https://github.com/MATPOWER/matpower).

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

1. Redistributions of source code must retain the above copyright notice,
   this list of conditions and the following disclaimer.

2. Redistributions in binary form must reproduce the above copyright notice,
   this list of conditions and the following disclaimer in the documentation
   and/or other materials provided with the distribution.

3. Neither the name of the copyright holder nor the names of its
   contributors may be used to endorse or promote products derived from
   this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE
LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF
THE POSSIBILITY OF SUCH DAMAGE.
```

**Citation**:

> R. D. Zimmerman, C. E. Murillo-Sanchez, and R. J. Thomas,
> "MATPOWER: Steady-State Operations, Planning and Analysis Tools
> for Power Systems Research and Education," IEEE Transactions on
> Power Systems, vol. 26, no. 1, pp. 12-19, Feb. 2011.

---

## MATPOWER (Runtime Dependency)

MATPOWER itself is **not included** in this distribution. Users must
install MATPOWER separately from https://matpower.org/. MATPOWER is
distributed under the 3-Clause BSD License (see above).

**Note**: The 3-Clause BSD License is compatible with GPL-3.0. Including
BSD-licensed files in a GPL-3.0 project is fully permissible.
