"""The body of a stranger (B9 Ceset): drawn when the client does not know whose corpse it is (ObjectViews).

On its back under its own torn cloak, soles at the origin, head towards +Z, like a fighter fallen in place. Only the face,
one hand and the boots show."""
from kit import main, model, noise  # first: it loads bpy


def drape(m, mat, rows, across, key, thick=.03):
    """rows: (z, half width, height of the ridge, x of the ridge). The hem lies on the ground."""
    grid = []
    for i, (z, half, high, lean) in enumerate(rows):
        line = []
        for k in range(across):
            t = k / (across - 1) * 2 - 1
            swell = max(0.0, 1 - abs(t) ** 2.2)
            y = .03 + high * swell + .018 * noise(key, i, k, 1) * swell
            x = lean * swell + half * t * (1 + .07 * noise(key, i, k, 2))
            line.append((x, y, z + .035 * noise(key, i, k, 3)))
        grid.append(line)
    m.sheet(grid, mat, thick)


@model
def prop_corpse(mk):
    cloak = mk.color("corpse_cloak", "5C4B45", .95)
    trousers = mk.color("corpse_trousers", "4E5258", .95)
    lining = mk.color("corpse_lining", "7A3A2C", .95)
    pale = mk.color("corpse_skin", "96755F", .8)
    m = mk.node()
    # Boots, toes up and fallen apart.
    for side, roll in ((-1, .42), (1, -.55)):
        x = side * .15
        m.box((.13, .11, .17), (x, .075, .14), "leather", (0, 0, roll), .022)
        m.box((.125, .19, .085), (x + side * .03, .17, .065), "leather", (-.12, 0, roll), .022, top=(.82, .8))
        m.box((.135, .022, .2), (x + side * .045, .165, .02), "charcoal", (1.45, 0, roll))
        # Legs apart, clear of the cloak up to the thighs: from above they say this is a person.
        m.tube([(x + side * .03, .09, .16), (side * .15, .095, .55), (side * .1, .11, .98)], [.066, .085, .105], trousers, 6)
    # The cloak over hips and chest, drawn in at the neck.
    drape(m, cloak, [(.8, .26, .17, .03), (.97, .33, .23, 0), (1.15, .27, .19, .01), (1.34, .36, .29, 0),
                     (1.5, .33, .22, 0), (1.58, .2, .12, 0)], 7, 3)
    # A torn corner thrown aside shows the lining.
    drape(m, lining, [(.6, .05, .02, 0), (.78, .12, .03, 0), (.96, .07, .02, 0)], 4, 11, .015)
    for node_x, z in ((-.36, 1.2),):
        m.slab([(-.07, -.05), (.06, -.07), (.09, .04), (-.02, .09)], .012, (node_x, .016, z), cloak, (1.571, 0, 0))
    # One arm out from under it, palm up.
    m.tube([(.24, .12, 1.4), (.47, .075, 1.17), (.52, .055, .93)], [.078, .062, .048], trousers, 7)
    m.box((.085, .038, .1), (.525, .045, .85), pale, (0, -.12, 0), .012)
    for i in range(4):
        m.rod((.497 + .019 * i, .044, .795), (.487 + .021 * i, .032 + .005 * i, .725 + .006 * i), .0095, pale, .008, 4)
    m.rod((.48, .048, .87), (.44, .033, .82), .012, pale, .009, 4)
    # The head, turned to one side, and the hood fallen back from it.
    m.ball((.2, .19, .23), (.025, .125, 1.69), pale, (0, .25, -.3), 2)
    m.ball((.21, .15, .21), (.01, .12, 1.76), "leather", (0, .25, -.3), 2, .012)
    m.box((.034, .045, .06), (.06, .212, 1.685), pale, (0, .25, -.3), .01, top=(.5, .6))
    for dx, dz in ((-.008, .042), (.09, .02)):
        m.box((.042, .012, .018), (dx, .208, 1.69 + dz), "shadow", (0, .25, -.3))
    drape(m, cloak, [(1.6, .17, .04, 0), (1.76, .24, .05, 0), (1.9, .19, .025, -.02), (1.98, .06, .0, -.03)], 6, 7, .02)


main()
