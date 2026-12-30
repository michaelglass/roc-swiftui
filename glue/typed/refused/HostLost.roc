## The hosted function of hosted-box-lost.roc.
HostLost := [].{
	hold! : Box({ n : U64 }), Box({ n : U64 }) => { one : Box({ n : U64 }), count : U64 }
}
