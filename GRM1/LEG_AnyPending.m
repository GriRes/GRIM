% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later


function pending = LEG_AnyPending(Grid)
% LEG_AnyPending  Return true if any LEG is not fully reconnected
    if ~isfield(Grid.Load, 'LEG') || isempty(Grid.Load.LEG.ID)
        pending = false;
        return;
    end
    legOn = GetStepValue(Grid, 'Grid.Load.LEG.IsOn', Grid.step);
    pending = any(legOn == 0);
end
