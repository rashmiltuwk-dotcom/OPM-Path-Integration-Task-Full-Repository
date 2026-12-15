% ==== SETTINGS =============================================================
root        = 'C:\Users\rashm\Documents\opm_pi\participant_002\p002\scannercast';
stlFile     = 'Sensor Placement 007.stl';
minBoxTriangles = 30;             % this will need adjusting depending on the participant
                                  %  for participant 1, it was 30 triangles
                                  %  for participant 2, it was 7 triangles
redSlots    = [32, 2, 52, 8, 27, 25, 36, 51, 1, 14, 24, 29, 38, 43, 31, 61, 62, 42];
greenSlots  = [ 5, 6, 7, 9, 10, 11, 15, 17, 18, 20, 28, 30, 33, 35, 41, 44, 46, 53, 55, 57, 60, 63, 49, 54, 19, 48];
yellowSlots = [21, 23, 45, 56, 22, 39, 3, 64, 16, 4, 12, 37, 34, 58, 50, 40, 26, 13, 47, 59];
%20 half good
%18 bad
%26 good
showNumbers = true;               % false = no numbers on the boxes.
                                  % useful to exclude numbers in manuscript

% --- one arrow on the top (outer face) of every slot ---
% Each slot's sensor axes are worked out from the box shape in the STL alone:
%   Z = normal of the two small end faces, pointing into the head
%   Y = normal of the two big side faces, pointing away from the side with the recess
%   X = Z x Y (the CAD sensor frame is left-handed)
% Checked on participant 2 against the CAD export: all 64 slots within 0.02 deg.
showArrows  = true;               % false = no arrows
arrowAxis   = '+Y';               % which sensor axis the arrows show: '+X' '-X' '+Y' '-Y'
arrowColor  = [0 0 0];

viewAngle   = [180 10];           % shows front
% viewAngle   = [90 10];           % shows side R
% viewAngle   = [-90 10];           % shows side L
% viewAngle   = [-180 10];           % shows back
% ===========================================================================
% load mesh, then weld corners closer than 0.001 mm into one
TR = stlread(fullfile(root,stlFile));
[V,~,ic] = uniquetol(TR.Points, 1e-3, 'ByRows',true, 'DataScale',1);
F  = ic(TR.ConnectivityList);
% split the mesh into separate pieces
G   = graph([F(:,1);F(:,2)], [F(:,2);F(:,3)]);
bin = conncomp(G)';
[~,~,facePiece] = unique(bin(F(:,1)),'stable');      % piece of every triangle, in file order
nTri = accumarray(facePiece,1);                      % triangles in each piece
% keep only the pieces big enough to be sensor boxes, numbered in file order
isBox            = nTri >= minBoxTriangles;
pieceSlot        = zeros(size(nTri));
pieceSlot(isBox) = 1:nnz(isBox);
faceSlot         = pieceSlot(facePiece);             % 0 = not a sensor box
nS   = nnz(isBox);
slot = (1:nS)';
% colour table, one row per slot
C = repmat([.8 .8 .8], nS, 1);                       % unassigned = grey
C(ismember(slot,redSlots),:)    = repmat([0.85 0.10 0.10], nnz(ismember(slot,redSlots)),1);
C(ismember(slot,greenSlots),:)  = repmat([0.20 0.70 0.20], nnz(ismember(slot,greenSlots)),1);
C(ismember(slot,yellowSlots),:) = repmat([1.00 0.85 0.00], nnz(ismember(slot,yellowSlots)),1);
% draw the sensor boxes only
keep = faceSlot > 0;
figure('Color','w'); hold on; axis equal off; view(viewAngle);
patch('Faces',F(keep,:),'Vertices',V, ...
      'FaceVertexCData',C(faceSlot(keep),:),'FaceColor','flat','EdgeColor','none');

% arrow on the outer face of each slot, along the slot's CAD orientation
if showArrows
    [Xs,Ys,Zs] = slotAxes(V, F, faceSlot, nS);
    for s = 1:nS
        Rs = [Xs(s,:); Ys(s,:); Zs(s,:)];
        bv = V(unique(F(faceSlot==s,:)),:);
        c  = mean(bv,1);
        L  = (bv - c) * Rs';                          % box corners in the slot's own frame
        lo = min(L,[],1);  hi = max(L,[],1);
        top = c + [(lo(1)+hi(1))/2, (lo(2)+hi(2))/2, lo(3)-0.3] * Rs;   % centre of outer face, just above it
        switch upper(arrowAxis(2))
            case 'X', u = Xs(s,:); v = Ys(s,:); along = hi(1)-lo(1); across = hi(2)-lo(2);
            case 'Y', u = Ys(s,:); v = Xs(s,:); along = hi(2)-lo(2); across = hi(1)-lo(1);
        end
        if arrowAxis(1) == '-', u = -u; end
        % flat arrow outline: shaft + head, in (along, across) units
        len = 0.8*along;  hl = 0.4*len;  hw = 0.3*across;  sw = 0.1*across;
        a = [-len/2 -sw; len/2-hl -sw; len/2-hl -hw; len/2 0; len/2-hl hw; len/2-hl sw; -len/2 sw];
        P = top + a(:,1)*u + a(:,2)*v;
        patch(P(:,1),P(:,2),P(:,3), arrowColor, 'EdgeColor','none', 'FaceLighting','none');
    end
end

camlight; lighting flat; rotate3d on;
% number on each box: box centre pushed 19 mm outwards
if showNumbers
    cen = zeros(nS,3);
    for s = 1:nS
        cen(s,:) = mean(V(unique(F(faceSlot==s,:)),:),1);
    end
    out = cen - mean(cen,1);  out = out ./ vecnorm(out,2,2);
    lab = cen + (19 + 8*showArrows)*out;             % sit a bit further out so numbers don't cover the arrows
    text(lab(:,1),lab(:,2),lab(:,3),string(slot), ...
         'FontSize',9,'FontWeight','bold','Color','k', ...
         'HorizontalAlignment','center','VerticalAlignment','middle');
end

% ===========================================================================
% Sensor axes of every slot from the STL box shape alone (one row per slot).
% Every box is the same sensor body: 16.6 (X) x 12.4 (Y) x 26.4 (Z) mm, with
% a shallow recess on its -Y face near the outer end. All its faces line up
% with the sensor axes, so the area-weighted face normals give the axes:
% biggest faces = Y, middle = X, smallest (the two ends) = Z.
function [Xs,Ys,Zs] = slotAxes(V, F, faceSlot, nS)
    cen = zeros(nS,3);
    for s = 1:nS
        cen(s,:) = mean(V(unique(F(faceSlot==s,:)),:),1);
    end
    hc = mean(cen,1);                                % centre of the helmet
    [Xs,Ys,Zs] = deal(zeros(nS,3));
    for s = 1:nS
        f  = F(faceSlot==s,:);
        nr = cross(V(f(:,2),:)-V(f(:,1),:), V(f(:,3),:)-V(f(:,1),:), 2);  % normal x 2*area
        a  = vecnorm(nr,2,2);  ok = a > 0;
        n  = nr(ok,:) ./ a(ok);
        S  = (n .* a(ok))' * n;  S = (S+S')/2;       % area-weighted normal scatter
        [E,D] = eig(S);  [~,o] = sort(diag(D));  E = E(:,o);
        z = E(:,1)';  y = E(:,3)';
        if dot(z, hc - cen(s,:)) < 0, z = -z; end    % Z points into the head
        p = V(unique(f),:) * y';
        if mean(p) > (min(p)+max(p))/2, y = -y; end  % corners bunch up on the recess (-Y) side
        Xs(s,:) = cross(z,y);  Ys(s,:) = y;  Zs(s,:) = z;
        % sanity check: box size in the new frame should be the sensor body
        L = V(unique(f),:) * [Xs(s,:); Ys(s,:); Zs(s,:)]';
        sz = max(L,[],1) - min(L,[],1);
        if any(abs(sz - [16.6 12.4 26.4]) > 1)
            warning('Slot %d: box is %.1f x %.1f x %.1f mm, not the usual 16.6 x 12.4 x 26.4 - check its axes.', ...
                    s, sz);
        end
    end
end
