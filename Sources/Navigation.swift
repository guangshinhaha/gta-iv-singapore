import Foundation

// Project stops onto the road segments, then use shortest paths through
// the intersections. The three central roads stop at the waterfront.
struct Navigation {
    struct Road {
        let a: CGPoint
        let b: CGPoint
        func project(_ p: CGPoint) -> CGPoint {
            CGPoint(x:min(b.x,max(a.x,p.x)),y:min(b.y,max(a.y,p.y)))
        }
    }
    let roads: [Road]
    let junctions: [CGPoint]
    private var distance: [[CGFloat]]
    private var next: [[Int]]
    init(_ world: World) {
        let xs = world.roadXs, zs = world.roadZs
        roads = xs.map { Road(a:CGPoint(x:$0,y:abs($0)==240 ? -290 : -40),b:CGPoint(x:$0,y:285)) }
            + zs.map { Road(a:CGPoint(x:-290,y:$0),b:CGPoint(x:290,y:$0)) }
        let nodes = xs.flatMap { x in zs.map { CGPoint(x:x,y:$0) } }
        junctions = nodes
        let indices = nodes.indices
        distance = nodes.map { a in nodes.map { b in
            a.x == b.x || a.y == b.y ? a.distance(to:b) : .infinity
        } }
        next = nodes.map { _ in Array(indices) }
        for k in indices { for i in indices { for j in indices {
            let through = distance[i][k]+distance[k][j]
            if through < distance[i][j] {
                distance[i][j] = through
                next[i][j] = next[i][k]
            }
        } } }
    }
    func nearest(_ p: CGPoint) -> Road {
        roads.min { $0.project(p).distance(to:p) < $1.project(p).distance(to:p) }!
    }
    func route(from p: CGPoint, to q: CGPoint) -> [CGPoint] {
        let first = nearest(p), last = nearest(q)
        let a = first.project(p), b = last.project(q)
        var result = [p,a]
        if first.a != last.a {
            var best = CGFloat.infinity, u = 0, v = 0
            for (i,x) in junctions.enumerated() where first.project(x) == x {
                for (j,y) in junctions.enumerated() where last.project(y) == y {
                    let cost = x.distance(to:a) + distance[i][j] + y.distance(to:b)
                    if cost < best { best = cost; u = i; v = j }
                }
            }
            result.append(junctions[u])
            while u != v { u = next[u][v]; result.append(junctions[u]) }
        }
        result += [b,q]
        return result
    }
}

extension CGPoint {
    func distance(to other: CGPoint) -> CGFloat { hypot(x-other.x,y-other.y) }
}
