% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function GRMs_DisplayInformation(GRMsInfo)
% GRMs_DisplayInformation  Display GRIM banner and session information

W = 62;  % banner width

disp(repmat('*', 1, W));
disp(' ');
disp([blanks(floor((W - length(['<', GRMsInfo.Name, '>']))/2)), '<', GRMsInfo.Name, '>']);
disp([blanks(floor((W - length(GRMsInfo.FullName))/2)), GRMsInfo.FullName]);
ver_line = sprintf('Version %s', GRMsInfo.Version);
disp([blanks(floor((W - length(ver_line))/2)), ver_line]);
disp([blanks(floor((W - length(GRMsInfo.Date))/2)), GRMsInfo.Date]);
disp(' ');

% Word-wrapped copyright
copyText = GRMsInfo.CopyrightInfo;
maxLen = W - 4;
while ~isempty(copyText)
    if length(copyText) <= maxLen
        disp(['  ', copyText]);
        copyText = '';
    else
        idx = find(copyText(1:maxLen) == ' ', 1, 'last');
        if isempty(idx), idx = maxLen; end
        disp(['  ', copyText(1:idx-1)]);
        copyText = strtrim(copyText(idx+1:end));
    end
end

disp(' ');
disp(['  Host:      Matlab ', version]);
disp(['  Session:   ', datestr(now, 0)]);
disp(['  Path:      ', pwd]);
disp(['  Author:    ', GRMsInfo.Author]);
disp(['  Email:     ', GRMsInfo.EmailAddress]);
disp(['  Website:   ', GRMsInfo.Website]);
if isfield(GRMsInfo,'Profile'),  disp(['  Profile:   ', GRMsInfo.Profile]);  end
if isfield(GRMsInfo,'Homepage'), disp(['  Homepage:  ', GRMsInfo.Homepage]); end
disp(' ');
disp(repmat('*', 1, W));
disp(' ');
