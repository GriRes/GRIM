% ************************************************************
%    GRIM(TM) - Generic Restoration Intelligent Milestone
%    Version 4.0.0 (2026)
%
%    A tool of the GriRes(TM) Suite
%    (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% Author:   Dr. Francis Yunhe Hou
% Contact:  fyhou@vt.edu, yunhe.hou@gmail.com
% Profile:  https://ece.vt.edu/people/profile/francis-hou.html
% Homepage: https://francisyhou.github.io
% Website:  https://github.com/GriRes/GRIM
%
% ============================================================
% LICENSE
% ============================================================
% This program is free software: you can redistribute it and/or
% modify it under the terms of the GNU General Public License as
% published by the Free Software Foundation, either version 3 of
% the License, or (at your option) any later version.
%
% This program is distributed in the hope that it will be useful,
% but WITHOUT ANY WARRANTY; without even the implied warranty of
% MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
% GNU General Public License for more details.
%
% You should have received a copy of the GNU General Public License
% along with this program. If not, see <https://www.gnu.org/licenses/>.
%
% DUAL LICENSING:
%   This software is also available under a commercial license for
%   closed-source or proprietary use where GPL terms cannot be met.
%   Contact: fyhou@vt.edu, yunhe.hou@gmail.com
%
% ============================================================
% AI-ASSISTED DEVELOPMENT NOTICE
% ============================================================
% Portions of this software were developed with the assistance of
% Claude, an AI system made by Anthropic. All AI-generated code has
% been reviewed, tested, and validated by the author. The author
% assumes full responsibility for the correctness and quality of the
% final code.
%
% ============================================================
% HERITAGE & EVOLUTION
% ============================================================
% GRIM v3.0 is the open-source continuation and significant
% evolution of prior work on power system restoration decision
% support tools. It builds directly upon the Generic Restoration
% Milestone (GRM) methodology, originally developed and published in:
%
%   Y. Hou et al., "Computation of Milestones for Decision Support
%   during System Restoration," IEEE Trans. Power Syst., vol. 26,
%   no. 3, pp. 1399-1409, Aug. 2011.
%
% Previous implementations include:
%   HITS (Healing Touch for Power Systems) - open-source MATLAB
%   toolbox, versions 1.0 and 2.0, developed by Prof. Zhijun Qin,
%   released under the permissive 3-clause BSD license.
%
% ============================================================
% CITATION
% ============================================================
% If you use this software, please cite BOTH:
%   [1] Y. Hou, C.-C. Liu, K. Sun, P. Zhang, S. Liu, and
%       D. Mizumura, "Computation of Milestones for Decision
%       Support during System Restoration," IEEE Trans. Power
%       Syst., vol. 26, pp. 1399-1409, 2011.
%   [2] K. Sun, Y. Hou, W. Sun, and J. Qi, Power System Control
%       Under Cascading Failures, John Wiley & Sons, 2019.
%
% GRIM(TM) and GriRes(TM) are trademarks of Francis Yunhe Hou.
% ************************************************************


function GRIM_Launch()
%GRIM_LAUNCH  Main entry point for GRIM with video splash screen.
%
%   GRIM_Launch plays the GriRes(TM) splash video, then fades out and
%   launches the GRIM GUI with a smooth fade-in effect.
%
%   Place 'splash.mp4' in the Config/ subdirectory (or GRIM root).
%   The video plays in a borderless centred window. Press any key or
%   click to skip. After the video, the GUI appears with a fade-in.
%
%   A tool of the GriRes(TM) Suite  --  Grid Resilience Suite
%   Copyright (c) 2017-2026 Francis Yunhe Hou. GPL-3.0-or-later.
%
%   Usage:
%     >> GRIM_Launch

%% ---- Locate splash video ----
grimRoot  = fileparts(mfilename('fullpath'));
videoFile = fullfile(grimRoot, 'Config', 'splash.mp4');
if ~exist(videoFile, 'file')
    videoFile = fullfile(grimRoot, 'splash.mp4');
end
if ~exist(videoFile, 'file')
    warning('GRIM:noSplash', ...
        'Splash video not found (Config/splash.mp4). Launching GUI directly.');
    GRIM_GUI;
    return
end

%% ---- Read video ----
try
    vid = VideoReader(videoFile);
catch ME
    warning('GRIM:videoErr', 'Cannot read video: %s\nLaunching GUI.', ME.message);
    GRIM_GUI;
    return
end

vidW = vid.Width;
vidH = vid.Height;
fps  = vid.FrameRate;

%% ---- Try to load audio track ----
hasAudio = false;
ap = [];  % audioplayer handle
try
    [audioData, audioFs] = audioread(videoFile);
    hasAudio = true;
catch
    % No audio support for this format -- silent playback
end

%% ---- Compute display size (fit to screen, keep aspect ratio) ----
scr  = get(0, 'ScreenSize');          % [1 1 W H]
scrW = scr(3);  scrH = scr(4);
scale = min(scrH*0.78 / vidH, scrW*0.80 / vidW);
if scale > 1; scale = 1; end          % never upscale
dispW = round(vidW * scale);
dispH = round(vidH * scale);
figX  = round((scrW - dispW) / 2);
figY  = round((scrH - dispH) / 2);

%% ---- Shared state ----
skipFlag = false;

%% ---- Create borderless splash figure ----
fig = figure( ...
    'Name',             '', ...
    'NumberTitle',       'off', ...
    'MenuBar',          'none', ...
    'ToolBar',          'none', ...
    'Resize',           'off', ...
    'Color',            [0 0 0], ...
    'Position',         [figX figY dispW dispH], ...
    'Visible',          'off', ...
    'CloseRequestFcn',  @(~,~) doSkip(), ...
    'KeyPressFcn',      @(~,~) doSkip(), ...
    'WindowButtonDownFcn', @(~,~) doSkip());

% Try to remove window title bar via Java (best-effort)
try
    drawnow; pause(0.05);
    jF = get(handle(fig), 'JavaFrame');   %#ok<JAVFM>
    jW = jF.fHG2Client.getWindow;
    jW.setUndecorated(true);
catch
    % Fallback: keep default border -- still works fine
end

% Full-axes image display
ax = axes(fig, 'Units','normalized', 'Position',[0 0 1 1]);
axis(ax, 'off');

% Read first frame to initialise image object
vid.CurrentTime = 0;
firstFrame = readFrame(vid);
if size(firstFrame,1)~=dispH || size(firstFrame,2)~=dispW
    firstFrame = imresize(firstFrame, [dispH dispW]);
end

hImg = imshow(firstFrame, 'Parent', ax);
hold(ax, 'on');

% Dark overlay rectangle for fade effect (starts fully transparent)
hFade = fill(ax, ...
    [0 dispW dispW 0], [0 0 dispH dispH], ...
    'k', 'FaceAlpha', 0, 'EdgeColor', 'none');
set(ax, 'XLim', [0.5 dispW+0.5], 'YLim', [0.5 dispH+0.5]);

%% ---- Show window and start playback ----
set(fig, 'Visible', 'on');
drawnow;

% Start audio playback (synchronised with video start)
if hasAudio
    try
        ap = audioplayer(audioData, audioFs);  %#ok<TNMLP>
        play(ap);
    catch
        hasAudio = false;
    end
end

% Reset video to frame 1
vid.CurrentTime = 0;
frameDelay = 1 / fps;

%% ---- Frame-by-frame playback loop ----
while hasFrame(vid) && ishandle(fig) && ~skipFlag
    t0    = tic;
    frame = readFrame(vid);
    if size(frame,1)~=dispH || size(frame,2)~=dispW
        frame = imresize(frame, [dispH dispW]);
    end
    set(hImg, 'CData', frame);
    drawnow limitrate;
    pause(max(0, frameDelay - toc(t0)));
end

%% ---- Stop audio ----
stopAudio();

%% ---- Fade to black (~0.8 s) ----
if ishandle(fig) && ~skipFlag
    nSteps = 20;
    for k = 1:nSteps
        if ~ishandle(fig) || skipFlag; break; end
        set(hFade, 'FaceAlpha', k/nSteps);
        drawnow limitrate;
        pause(0.04);
    end
    if ishandle(fig); pause(0.3); end
end

%% ---- Close splash ----
if ishandle(fig)
    delete(fig);
end
drawnow;

%% ---- Launch GUI with fade-in ----
pause(0.15);
launchGUIWithFade();

% =====================================================================
%  Nested helpers
% =====================================================================

    function doSkip()
        skipFlag = true;
        stopAudio();
    end

    function stopAudio()
        if hasAudio && ~isempty(ap)
            try stop(ap); catch; end   %#ok<CTCH>
        end
    end

end  % GRIM_Launch


% =====================================================================
function launchGUIWithFade()
%LAUNCHGUIWITHFADE  Start GRIM_GUI and attempt a Java-opacity fade-in.

    GRIM_GUI;
    pause(0.15);

    % Find the main GUI figure
    allFigs = findall(0, 'Type', 'figure');
    guiFig  = gobjects(0);
    for fi = 1:numel(allFigs)
        nm = get(allFigs(fi), 'Name');
        if contains(nm, 'GRIM')
            guiFig = allFigs(fi);
            break
        end
    end
    if isempty(guiFig); return; end

    % Attempt Java-based opacity animation (fade in ~0.5 s)
    try
        drawnow; pause(0.05);
        jF = get(handle(guiFig), 'JavaFrame');   %#ok<JAVFM>
        jW = jF.fHG2Client.getWindow;
        jW.setOpacity(single(0));
        set(guiFig, 'Visible', 'on');
        drawnow;

        nSteps = 18;
        for k = 1:nSteps
            if ~ishandle(guiFig); break; end
            jW.setOpacity(single(k / nSteps));
            pause(0.028);
        end
        jW.setOpacity(single(1.0));
    catch
        % Java fade unavailable -- just ensure visible
        set(guiFig, 'Visible', 'on');
        drawnow;
    end
end
